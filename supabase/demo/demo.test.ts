/**
 * Banco de verdade em memória (PGlite): aplica as migrations e o demo.sql e
 * confere que o visitante só lê, só enxerga os próprios dados e que o seed
 * não apaga uma conta real.
 */
import { readdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { PGlite } from "@electric-sql/pglite";
import { beforeAll, describe, expect, it } from "vitest";

const DEMO = "d0000000-0000-4000-8000-000000000001";
const OWNER = "a0000000-0000-4000-8000-000000000002";
const path = (p: string) => fileURLToPath(new URL(p, import.meta.url));

const db = new PGlite();
const demoSql = readFileSync(path("./demo.sql"), "utf8");

const rows = async <T>(sql: string, params: unknown[] = []) => (await db.query<T>(sql, params)).rows;
const count = async (sql: string) => Number((await rows<{ n: number }>(`select count(*)::int as n from ${sql}`))[0].n);

/** Roda como um usuário logado chamando a API (papel authenticated + JWT). */
async function as<T>(uid: string, run: () => Promise<T>): Promise<T> {
  await db.exec(`select set_config('request.jwt.claim.sub', '${uid}', false); set role authenticated;`);
  try {
    return await run();
  } finally {
    await db.exec(`reset role; select set_config('request.jwt.claim.sub', '', false);`);
  }
}

const createUser = (id: string, email: string) =>
  db.query(`insert into auth.users (id, email, encrypted_password) values ($1, $2, 'hash-original')`, [id, email]);

let tables: string[] = [];
let beforeUser = "";

beforeAll(async () => {
  // o mínimo que o Supabase já traz pronto
  await db.exec(`
    create role anon; create role authenticated; create role service_role; create role supabase_auth_admin;
    create schema auth;
    create table auth.users (
      id uuid primary key, email text, phone text, encrypted_password text,
      raw_user_meta_data jsonb not null default '{}'::jsonb,
      created_at timestamptz not null default now());
    create function auth.uid() returns uuid language sql stable
      as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    grant usage on schema auth to anon, authenticated, supabase_auth_admin;
    grant all on auth.users to supabase_auth_admin;
    alter default privileges in schema public grant all on tables to anon, authenticated;
  `);
  const dir = path("../migrations/");
  for (const file of readdirSync(dir).filter((f) => f.endsWith(".sql")).sort()) {
    await db.exec(readFileSync(dir + file, "utf8"));
  }
  const first = await db.exec(demoSql);
  beforeUser = String((first.at(-1)?.rows[0] as { resultado: string }).resultado);

  await createUser(DEMO, "visitante@kairos.example");
  await db.exec(demoSql); // rodar de novo é o caminho normal
  tables = (await rows<{ tablename: string }>(`select tablename from pg_tables where schemaname = 'public'`)).map(
    (r) => r.tablename,
  );
}, 120_000);

describe("seed de demonstração", () => {
  it("avisa quando o usuário visitante ainda não existe", () => {
    expect(beforeUser).toContain("Falta criar o usuário visitante@kairos.example");
  });

  it("preenche todos os módulos com dados fictícios", async () => {
    const mine = (t: string) => count(`public.${t} where user_id = '${DEMO}'`);
    expect(await mine("accounts")).toBe(4);
    expect(await mine("credit_cards")).toBe(2);
    expect(await mine("recurrences")).toBe(9);
    expect(await mine("transactions")).toBeGreaterThan(120);
    expect(await mine("budgets")).toBe(5);
    expect(await mine("goals")).toBe(2);
    expect(await mine("goal_contributions")).toBe(12);
    expect(await mine("tasks")).toBe(11);
    expect(await mine("habits")).toBe(5);
    expect(await mine("habit_logs")).toBeGreaterThan(300);
    expect(await mine("notes")).toBe(3);
    expect(await mine("chat_messages")).toBe(8);
  });

  it("deixa os saldos fixos e positivos, sem fatura vencida em aberto", async () => {
    const balances = await rows<{ name: string; balance: string; initial_balance: string }>(
      `select a.name, b.balance, a.initial_balance from public.v_account_balances b
       join public.accounts a on a.id = b.account_id where a.user_id = $1 order by a.created_at`,
      [DEMO],
    );
    expect(balances.map((b) => [b.name, Number(b.balance)])).toEqual([
      ["Conta principal", 1124260],
      ["Reserva de emergência", 1980000],
      ["Carteira", 18650],
      ["Investimentos", 1345000],
    ]);
    for (const b of balances) expect(Number(b.initial_balance)).toBeGreaterThanOrEqual(0);

    const overdue = await count(
      `public.v_card_invoices i join public.credit_cards c on c.id = i.card_id
       where i.invoice_month + (c.due_day - 1) < (now() at time zone 'America/Sao_Paulo')::date and i.charges > i.paid`,
    );
    expect(overdue).toBe(0);
  });

  // o seed roda todo dia: tem de fazer sentido em qualquer data
  it.each(["2027-01-01", "2027-02-06", "2027-02-28", "2027-03-31", "2027-05-10", "2027-07-21", "2027-12-31"])(
    "funciona se refeito em %s",
    async (day) => {
      await db.query("select private.reset_demo($1::date)", [day]);
      const month = `${day.slice(0, 7)}-01`;
      const [totals] = await rows<{ income: string; spent: string }>(
        `select sum(amount) filter (where type = 'income') as income,
                sum(amount) filter (where type = 'expense') as spent
         from public.transactions
         where user_id = $1 and date >= $2::date and date < $2::date + interval '1 month'`,
        [DEMO, month],
      );
      // o mês aparece com renda e sem estourar o semáforo vermelho (90%)
      expect(Number(totals.spent)).toBeGreaterThan(0);
      expect(Number(totals.spent)).toBeLessThan(Number(totals.income) * 0.9);
      const negative = await count(`public.accounts where user_id = '${DEMO}' and initial_balance < 0`);
      expect(negative).toBe(0);
      const overdue = await count(
        `public.v_card_invoices i join public.credit_cards c on c.id = i.card_id
         where i.invoice_month + (c.due_day - 1) < '${day}'::date and i.charges > i.paid`,
      );
      expect(overdue).toBe(0);
    },
  );

  it("pode ser refeito quantas vezes for preciso, sem duplicar", async () => {
    await db.exec("select private.reset_demo()");
    const before = await count("public.transactions");
    await db.exec("select private.reset_demo()");
    expect(await count("public.transactions")).toBe(before);
    expect(await count("public.accounts")).toBe(4);
  });
});

describe("somente leitura, garantido pelo banco", () => {
  it("lê os próprios dados e é reconhecido como demonstração", async () => {
    await as(DEMO, async () => {
      expect(await count("public.accounts")).toBe(4);
      expect((await rows<{ ok: boolean }>("select public.is_demo_account() as ok"))[0].ok).toBe(true);
    });
  });

  it("não insere, altera nem apaga em tabela nenhuma", async () => {
    expect(tables.length).toBeGreaterThanOrEqual(17);
    await as(DEMO, async () => {
      for (const table of tables) {
        const column = (
          await rows<{ column_name: string }>(
            `select column_name from information_schema.columns
             where table_schema = 'public' and table_name = $1 order by ordinal_position limit 1`,
            [table],
          )
        )[0].column_name;
        for (const sql of [
          `insert into public.${table} default values`,
          `update public.${table} set ${column} = ${column}`,
          `delete from public.${table}`,
        ]) {
          await expect(db.query(sql), `${table}: ${sql}`).rejects.toThrow(/somente leitura|permission denied/i);
        }
      }
    });
    expect(await count("public.accounts")).toBe(4);
  });

  it("nem pelas funções da API", async () => {
    await as(DEMO, async () => {
      await expect(db.query("select public.generate_recurring_transactions('2030-01-01')")).rejects.toThrow(
        /somente leitura/i,
      );
    });
  });

  it("outra pessoa continua escrevendo e não enxerga a demonstração", async () => {
    await db.query("insert into public.allowed_emails (email) values ('dono@exemplo.com')");
    await createUser(OWNER, "dono@exemplo.com");
    await as(OWNER, async () => {
      expect(await count("public.accounts")).toBe(0);
      expect((await rows<{ ok: boolean }>("select public.is_demo_account() as ok"))[0].ok).toBe(false);
      await db.query(`insert into public.notes (user_id, title, body) values ($1, 'minha', 'nota')`, [OWNER]);
      expect(await count("public.notes")).toBe(1);
    });
  });

  it("o visitante não consegue trocar a senha nem o e-mail pela API de login", async () => {
    await db.exec("set session authorization supabase_auth_admin");
    try {
      await db.exec(`update auth.users set encrypted_password = 'invadida', email = 'x@y.com' where id = '${DEMO}'`);
      await db.exec(`update auth.users set encrypted_password = 'nova' where id = '${OWNER}'`);
    } finally {
      await db.exec("set session authorization postgres"); // o PGlite ignora o "reset"
    }
    const users = await rows<{ id: string; email: string; encrypted_password: string }>(
      "select id, email, encrypted_password from auth.users",
    );
    const demo = users.find((u) => u.id === DEMO)!;
    expect([demo.email, demo.encrypted_password]).toEqual(["visitante@kairos.example", "hash-original"]);
    expect(users.find((u) => u.id === OWNER)!.encrypted_password).toBe("nova");
  });

  it("para de aceitar visitantes se surgir uma tabela sem a trava", async () => {
    await db.exec("create table public.nova_tabela (id int)");
    try {
      await as(DEMO, async () => {
        expect((await rows<{ ok: boolean }>("select public.is_demo_account() as ok"))[0].ok).toBe(false);
      });
    } finally {
      await db.exec("drop table public.nova_tabela");
    }
  });
});

describe("proteção dos dados reais", () => {
  it("se recusa a usar uma conta que já tem dados", async () => {
    await db.exec(`create or replace function private.demo_email() returns text language sql immutable
      set search_path = '' as $$ select 'dono@exemplo.com'::text $$`);
    await expect(db.query("select private.reset_demo()")).rejects.toThrow(/já tem dados/);
    expect(await count(`public.notes where user_id = '${OWNER}'`)).toBe(1);
  });
});

describe("desligar", () => {
  it("o remover.sql tira todas as travas sem tocar nos dados das outras contas", async () => {
    await db.exec(readFileSync(path("./remover.sql"), "utf8"));
    expect(await count("pg_trigger where tgname in ('demo_read_only', 'demo_keep_login')")).toBe(0);
    expect(await count("pg_proc where proname in ('reset_demo', 'is_demo_account', 'block_demo_writes')")).toBe(0);
    expect(await count(`public.notes where user_id = '${OWNER}'`)).toBe(1);
  });
});
