-- =====================================================================
-- KAIROS · Modo demonstração (OPCIONAL: não é uma migration)
--
-- Cria as regras da conta de visitante (somente leitura) e a função que
-- preenche essa conta com dados fictícios, refeitos todo dia.
-- Passo a passo: supabase/demo/README.md
--
-- Rode no SQL Editor do Supabase DEPOIS das migrations. Pode rodar de novo
-- quantas vezes quiser; depois de uma migration que crie tabela, rode outra vez.
-- =====================================================================

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- E-mail da conta de visitante (o mesmo da variável DEMO_EMAIL do deploy).
create or replace function private.demo_email()
returns text language sql immutable set search_path = ''
as $$ select 'visitante@kairos.example'::text $$;

insert into public.allowed_emails (email) values (private.demo_email())
on conflict do nothing;

-- Contas marcadas como demonstração (preenchida por private.reset_demo).
create table if not exists private.demo_users (
  user_id uuid primary key references auth.users (id) on delete cascade
);
revoke all on private.demo_users from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 1. Somente leitura, garantida pelo banco
--    O visitante tem uma sessão de verdade e pode chamar a API direto, então
--    a trava não pode ficar só na tela. Vale para todas as tabelas.
-- ---------------------------------------------------------------------
create or replace function private.block_demo_writes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from private.demo_users d where d.user_id = (select auth.uid())) then
    raise exception 'Modo demonstração: somente leitura.' using errcode = '42501';
  end if;
  return null;
end;
$$;

do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('drop trigger if exists demo_read_only on public.%I', t);
    execute format(
      'create trigger demo_read_only before insert or update or delete on public.%I
         for each statement execute function private.block_demo_writes()', t);
  end loop;
end;
$$;

-- A senha e o e-mail do visitante não mudam pela API de login (senão o
-- primeiro visitante poderia trocar a senha e derrubar a demonstração).
-- O gatilho só dispara quando esses campos mudam: o login comum não passa aqui.
create or replace function private.keep_demo_login()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if session_user = 'supabase_auth_admin'
     and exists (select 1 from private.demo_users d where d.user_id = old.id) then
    new.email := old.email;
    new.encrypted_password := old.encrypted_password;
    new.phone := old.phone;
  end if;
  return new;
end;
$$;

drop trigger if exists demo_keep_login on auth.users;
create trigger demo_keep_login
  before update on auth.users
  for each row
  when (old.email is distinct from new.email
     or old.encrypted_password is distinct from new.encrypted_password
     or old.phone is distinct from new.phone)
  execute function private.keep_demo_login();

-- O app pergunta isto antes de deixar o visitante entrar. Só responde "sim" se
-- a conta está marcada E todas as tabelas estão travadas (falha para o lado
-- seguro se uma migration nova criar tabela e este arquivo não for rodado).
create or replace function public.is_demo_account()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.demo_users d where d.user_id = (select auth.uid()))
    and not exists (
      select 1
      from pg_catalog.pg_tables t
      where t.schemaname = 'public'
        and not exists (
          select 1 from pg_catalog.pg_trigger g
          where g.tgrelid = pg_catalog.format('public.%I', t.tablename)::regclass
            and g.tgname = 'demo_read_only'
        )
    );
$$;
revoke execute on function public.is_demo_account() from public, anon;
grant execute on function public.is_demo_account() to authenticated;

-- ---------------------------------------------------------------------
-- 2. Dados fictícios
-- ---------------------------------------------------------------------

-- Em qual fatura cai uma compra (mesma regra do app, RN-06).
create or replace function private.demo_invoice_month(p_date date, p_closing int, p_due int)
returns date
language sql
immutable
set search_path = ''
as $$
  with base as (select date_trunc('month', p_date)::date as m),
  c as (
    select case
             when p_date >= m + (least(p_closing, extract(day from (m + interval '1 month - 1 day'))::int) - 1)
             then (m + interval '1 month')::date
             else m
           end as closing_month
    from base
  )
  select case when p_due > p_closing then closing_month
              else (closing_month + interval '1 month')::date end
  from c;
$$;

-- Apaga e recria os dados do visitante, com datas relativas a hoje
-- (p_today só existe para os testes simularem outros dias).
create or replace function private.reset_demo(p_today date default null)
returns text
language plpgsql
set search_path = ''
as $$
declare
  uid uuid;
  today date := coalesce(p_today, (now() at time zone 'America/Sao_Paulo')::date);
  m0 date := date_trunc('month', coalesce(p_today, (now() at time zone 'America/Sao_Paulo')::date))::date;
  started timestamptz;
  acc_main uuid;
  acc_reserve uuid;
  acc_wallet uuid;
  acc_invest uuid;
  card_a uuid;
  card_b uuid;
  t_coffee uuid;
  t_ride uuid;
  r_call uuid;
  n_idea uuid;
begin
  select u.id into uid from auth.users u where lower(u.email) = private.demo_email();
  if uid is null then
    return 'Falta criar o usuário ' || private.demo_email()
      || ' em Authentication > Users. Depois rode: select private.reset_demo();';
  end if;

  -- Proteção dos dados reais: esta função APAGA tudo da conta. Ela só mexe
  -- numa conta que já é de demonstração ou que ainda está vazia.
  if not exists (select 1 from private.demo_users d where d.user_id = uid)
     and (exists (select 1 from public.accounts where user_id = uid)
       or exists (select 1 from public.transactions where user_id = uid)
       or exists (select 1 from public.tasks where user_id = uid)
       or exists (select 1 from public.notes where user_id = uid)
       or exists (select 1 from public.habits where user_id = uid)) then
    raise exception 'A conta % já tem dados. A demonstração só pode usar uma conta nova.', private.demo_email();
  end if;

  insert into private.demo_users (user_id) values (uid) on conflict do nothing;

  delete from public.push_deliveries where user_id = uid;
  delete from public.push_subscriptions where user_id = uid;
  delete from public.chat_messages where user_id = uid;
  delete from public.habit_logs where user_id = uid;
  delete from public.habits where user_id = uid;
  delete from public.goal_contributions where user_id = uid;
  delete from public.goals where user_id = uid;
  delete from public.budgets where user_id = uid;
  delete from public.transactions where user_id = uid;
  delete from public.recurrences where user_id = uid;
  delete from public.credit_cards where user_id = uid;
  delete from public.tasks where user_id = uid;
  delete from public.notes where user_id = uid;
  delete from public.accounts where user_id = uid;

  started := ((m0 - interval '6 months')::date + time '12:00') at time zone 'America/Sao_Paulo';

  update public.profiles
  set name = 'Alex', onboarded_at = started, health_green_max = 70, health_yellow_max = 90
  where id = uid;

  -- Contas (o saldo inicial é ajustado no fim, para o saldo de hoje ficar fixo)
  insert into public.accounts (user_id, name, type, created_at)
  values (uid, 'Conta principal', 'checking', started) returning id into acc_main;
  insert into public.accounts (user_id, name, type, created_at)
  values (uid, 'Reserva de emergência', 'savings', started + interval '1 minute') returning id into acc_reserve;
  insert into public.accounts (user_id, name, type, created_at)
  values (uid, 'Carteira', 'wallet', started + interval '2 minutes') returning id into acc_wallet;
  insert into public.accounts (user_id, name, type, created_at)
  values (uid, 'Investimentos', 'investment', started + interval '3 minutes') returning id into acc_invest;

  insert into public.credit_cards (user_id, name, credit_limit, closing_day, due_day, default_account_id, created_at)
  values (uid, 'Roxo', 900000, 28, 5, acc_main, started) returning id into card_a;
  insert into public.credit_cards (user_id, name, credit_limit, closing_day, due_day, default_account_id, created_at)
  values (uid, 'Azul', 450000, 15, 22, acc_main, started + interval '1 minute') returning id into card_b;

  -- Salário e contas fixas
  insert into public.recurrences
    (user_id, kind, description, amount, day_of_month, account_id, category_id, starts_on)
  select uid, v.kind, v.description, v.amount, v.day, acc_main, c.id, (m0 - interval '5 months')::date
  from (values
    ('income',  'Salário',              950000,  5, 'Salário'),
    ('expense', 'Aluguel',              185000, 10, 'Moradia'),
    ('expense', 'Energia elétrica',      16840, 12, 'Contas e taxas'),
    ('expense', 'Internet',               9990, 15, 'Contas e taxas'),
    ('expense', 'Plano de celular',       5990, 22, 'Contas e taxas'),
    ('expense', 'Academia',              11990,  8, 'Saúde'),
    ('expense', 'Streaming de vídeo',     4490, 18, 'Assinaturas'),
    ('expense', 'Streaming de música',    2190, 20, 'Assinaturas'),
    ('expense', 'Curso de inglês',       18900, 25, 'Educação')
  ) as v(kind, description, amount, day, category)
  join public.categories c on c.user_id = uid and c.name = v.category;

  -- Meses anteriores, o atual e o próximo (vencido = pago; o resto, agendado)
  insert into public.transactions
    (user_id, type, amount, date, status, description, account_id, category_id, recurrence_id, recurrence_month)
  select r.user_id, r.kind, r.amount, d.due,
         case when d.due < today then 'settled' else 'pending' end,
         r.description, r.account_id, r.category_id, r.id, g.m
  from public.recurrences r
  cross join (select (m0 - make_interval(months => k))::date as m from generate_series(-1, 5) as k) g
  cross join lateral (
    select g.m + (least(r.day_of_month::int, extract(day from (g.m + interval '1 month - 1 day'))::int) - 1) as due
  ) d
  where r.user_id = uid;

  -- Gastos do dia a dia (valores variam um pouco de um mês para outro)
  insert into public.transactions
    (user_id, type, amount, date, status, description, account_id, category_id)
  select uid, 'expense',
         (v.base + v.base * (abs(hashtext(v.description || d.date::text)) % 31 - 15) / 100) / 10 * 10,
         d.date, 'settled', v.description,
         case v.wallet when true then acc_wallet else acc_main end, c.id
  from (values
    ( 2, 'Supermercado',          38000, 'Mercado',          false),
    ( 9, 'Feira da semana',        9500, 'Mercado',          true),
    (16, 'Supermercado',          31000, 'Mercado',          false),
    (24, 'Hortifrúti',            12000, 'Mercado',          false),
    ( 3, 'Café na padaria',        1850, 'Alimentação fora', true),
    ( 7, 'Almoço no centro',       4200, 'Alimentação fora', false),
    (13, 'Pizza com a família',    8900, 'Alimentação fora', false),
    (19, 'Café na padaria',        1600, 'Alimentação fora', true),
    (27, 'Hambúrguer',             5400, 'Alimentação fora', false),
    ( 4, 'Uber',                   2390, 'Transporte',       false),
    (11, 'Gasolina',              21000, 'Transporte',       false),
    (18, 'Uber',                   3150, 'Transporte',       false),
    (26, 'Estacionamento',         2500, 'Transporte',       true),
    (14, 'Cinema',                 6400, 'Lazer',            false),
    (21, 'Bar com amigos',        11800, 'Lazer',            false),
    (17, 'Farmácia',               7300, 'Saúde',            false)
  ) as v(day, description, base, category, wallet)
  cross join (select (m0 - make_interval(months => k))::date as m from generate_series(0, 5) as k) g
  cross join lateral (
    select g.m + (least(v.day, extract(day from (g.m + interval '1 month - 1 day'))::int) - 1) as date
  ) d
  join public.categories c on c.user_id = uid and c.name = v.category
  where d.date < today;

  -- Um lançamento de hoje e um de ontem (também aparecem no Registrar)
  insert into public.transactions (user_id, type, amount, date, status, description, account_id, category_id)
  select uid, 'expense', 1250, today, 'settled', 'Café na padaria', acc_main, c.id
  from public.categories c where c.user_id = uid and c.name = 'Alimentação fora'
  returning id into t_coffee;

  insert into public.transactions (user_id, type, amount, date, status, description, account_id, category_id)
  select uid, 'expense', 2390, today - 1, 'settled', 'Uber', acc_main, c.id
  from public.categories c where c.user_id = uid and c.name = 'Transporte'
  returning id into t_ride;

  -- Renda extra em alguns meses
  insert into public.transactions (user_id, type, amount, date, status, description, account_id, category_id)
  select uid, 'income', v.amount, d.date, 'settled', 'Freela de design', acc_main, c.id
  from (values (4, 95000), (2, 140000), (1, 110000)) as v(months_ago, amount)
  cross join lateral (select ((m0 - make_interval(months => v.months_ago))::date + 19) as date) d
  join public.categories c on c.user_id = uid and c.name = 'Renda extra';

  -- Dinheiro guardado todo mês (transferências não contam como gasto)
  insert into public.transactions
    (user_id, type, amount, date, status, description, account_id, transfer_account_id)
  select uid, 'transfer', v.amount, d.date, 'settled', v.description, acc_main,
         case v.target when 'reserva' then acc_reserve else acc_invest end
  from (values ('Guardar para a reserva', 270000, 'reserva'), ('Aporte mensal', 190000, 'investimentos'))
    as v(description, amount, target)
  cross join (select (m0 - make_interval(months => k))::date as m from generate_series(0, 5) as k) g
  cross join lateral (select g.m + 5 as date) d
  where d.date < today;

  -- Compras à vista nos cartões
  insert into public.transactions
    (user_id, type, amount, date, status, description, category_id, card_id, invoice_month)
  select uid, 'expense',
         (v.base + v.base * (abs(hashtext(v.description || d.date::text)) % 31 - 15) / 100) / 10 * 10,
         d.date, 'settled', v.description, c.id,
         case v.card when 'a' then card_a else card_b end,
         case v.card when 'a' then private.demo_invoice_month(d.date, 28, 5)
                     else private.demo_invoice_month(d.date, 15, 22) end
  from (values
    ( 3, 'Supermercado online',  24000, 'Mercado',          'a', 1),
    ( 8, 'Delivery',              6800, 'Alimentação fora', 'a', 1),
    (12, 'Farmácia',              5600, 'Saúde',            'a', 2),
    (15, 'Roupas',               18900, 'Compras',          'a', 2),
    (22, 'Delivery',              5400, 'Alimentação fora', 'a', 1),
    ( 6, 'Livraria',              8900, 'Educação',         'b', 2),
    (10, 'Armazenamento na nuvem',  990, 'Assinaturas',     'b', 1),
    (20, 'Posto de gasolina',    19000, 'Transporte',       'b', 1)
  ) as v(day, description, base, category, card, every)
  cross join (select k, (m0 - make_interval(months => k))::date as m from generate_series(0, 5) as k) g
  cross join lateral (select g.m + (v.day - 1) as date) d
  join public.categories c on c.user_id = uid and c.name = v.category
  where d.date <= today and g.k % v.every = 0;

  -- Compras parceladas (uma linha por parcela, cada uma na sua fatura)
  insert into public.transactions
    (user_id, type, amount, date, status, description, category_id, card_id, invoice_month,
     installment_group_id, installment_number, installment_total)
  select uid, 'expense',
         p.total / p.n + case when i = 1 then p.total % p.n else 0 end,
         (p.bought + make_interval(months => i - 1))::date, 'settled', p.description, c.id,
         case p.card when 'a' then card_a else card_b end,
         (case p.card when 'a' then private.demo_invoice_month(p.bought, 28, 5)
                      else private.demo_invoice_month(p.bought, 15, 22) end
            + make_interval(months => i - 1))::date,
         p.group_id, i, p.n
  from (
    select 'Notebook' as description, 429900 as total, 10 as n, 'a' as card, 'Compras' as category,
           ((m0 - interval '4 months')::date + 7) as bought, gen_random_uuid() as group_id
    union all
    select 'Passagem aérea', 138600, 6, 'b', 'Lazer',
           ((m0 - interval '2 months')::date + 11), gen_random_uuid()
  ) p
  cross join lateral generate_series(1, p.n) as i
  join public.categories c on c.user_id = uid and c.name = p.category;

  -- Faturas vencidas foram pagas; a atual fica em aberto
  insert into public.transactions
    (user_id, type, amount, date, status, description, account_id, card_id, invoice_month)
  select uid, 'transfer', f.total, f.due, 'settled', 'Fatura ' || f.name, acc_main, f.card_id, f.invoice_month
  from (
    select t.card_id, cc.name, t.invoice_month, sum(t.amount) as total,
           t.invoice_month + (cc.due_day::int - 1) as due
    from public.transactions t
    join public.credit_cards cc on cc.id = t.card_id
    where t.user_id = uid and t.type = 'expense'
    group by t.card_id, cc.name, cc.due_day, t.invoice_month
  ) f
  where f.due < today;

  -- Orçamento por categoria
  insert into public.budgets (user_id, category_id, month, amount)
  select uid, c.id, (m0 - interval '5 months')::date, v.amount
  from (values
    ('Mercado', 140000), ('Alimentação fora', 60000), ('Transporte', 70000),
    ('Lazer', 40000), ('Compras', 80000)
  ) as v(category, amount)
  join public.categories c on c.user_id = uid and c.name = v.category;

  -- Planos
  with plans as (
    insert into public.goals
      (user_id, kind, title, target_amount, monthly_amount, months_planned, rate_pct_month, starts_on)
    values
      (uid, 'purchase', 'Viagem para o Chile', 750000, 62500, 12, 0.8, (m0 - interval '5 months')::date),
      (uid, 'debt', 'Quitar o empréstimo do carro', 480000, 40000, 12, 1.9, (m0 - interval '7 months')::date)
    returning id, kind, monthly_amount
  )
  insert into public.goal_contributions (user_id, goal_id, amount, date)
  select uid, plans.id, plans.monthly_amount, (m0 - make_interval(months => k))::date + 6
  from plans
  cross join lateral generate_series(1, case plans.kind when 'purchase' then 5 else 7 end) as k;

  -- Tarefas e lembretes
  insert into public.tasks (user_id, kind, title, due_date, priority) values
    (uid, 'task', 'Pagar o IPVA',                     today,      'high'),
    (uid, 'task', 'Agendar dentista',                 today + 3,  'normal'),
    (uid, 'task', 'Renovar a CNH',                    today + 12, 'high'),
    (uid, 'task', 'Declarar o imposto de renda',      today + 75, 'normal'),
    (uid, 'task', 'Organizar os documentos de casa',  null,       'low');

  insert into public.tasks (user_id, kind, title, due_date, status, completed_at) values
    (uid, 'task', 'Cancelar a assinatura que não uso', today - 1, 'done', now() - interval '1 day'),
    (uid, 'task', 'Levar o carro na revisão',          today - 4, 'done', now() - interval '4 days');

  insert into public.tasks (user_id, kind, title, due_date, remind_at)
  values (uid, 'reminder', 'Ligar para a família', today + 1,
          ((today + 1) + time '19:00') at time zone 'America/Sao_Paulo')
  returning id into r_call;
  insert into public.tasks (user_id, kind, title, due_date, remind_at)
  values (uid, 'reminder', 'Reunião com o contador', today + 5,
          ((today + 5) + time '10:00') at time zone 'America/Sao_Paulo');
  insert into public.tasks (user_id, kind, title, repeat_weekdays, remind_time) values
    (uid, 'reminder', 'Beber um copo de água', '{1,2,3,4,5,6,7}', '10:00'),
    (uid, 'reminder', 'Revisar os gastos da semana', '{7}', '18:00');

  -- Hábitos e o histórico de cada um
  insert into public.habits (user_id, name, weekdays, created_at) values
    (uid, 'Beber 2,5 L de água',    '{1,2,3,4,5,6,7}', started),
    (uid, 'Ler 20 minutos',         '{1,2,3,4,5,6,7}', started + interval '1 minute'),
    (uid, 'Treinar',                '{1,3,5}',         started + interval '2 minutes'),
    (uid, 'Estudar inglês',         '{2,4,6}',         started + interval '3 minutes'),
    (uid, 'Dormir antes das 23h',   '{1,2,3,4,5,6,7}', started + interval '4 minutes');

  insert into public.habit_logs (user_id, habit_id, date)
  select uid, h.id, d.date
  from public.habits h
  join (values
    ('Beber 2,5 L de água', 88, 12, true),
    ('Ler 20 minutos',      72,  6, true),
    ('Treinar',             80,  4, false),
    ('Estudar inglês',      66,  2, false),
    ('Dormir antes das 23h', 55, 0, false)
  ) as v(name, rate, streak, done_today) on v.name = h.name
  cross join lateral (select today - k as date, k from generate_series(0, 182) as k) d
  where h.user_id = uid
    and extract(isodow from d.date)::smallint = any (h.weekdays)
    and case
          when d.k = 0 then v.done_today
          when d.k <= v.streak then true
          else abs(hashtext(v.name || d.date::text)) % 100 < v.rate
        end;

  -- Notas
  insert into public.notes (user_id, title, body, pinned) values
    (uid, 'Ideias de presente', E'Livro de receitas\nFone de ouvido\nVale de um jantar', true),
    (uid, 'Lista do mercado', E'Café\nArroz\nFrutas\nDetergente', false);
  insert into public.notes (user_id, title, body)
  values (uid, 'Metas do próximo ano', 'Reserva de 6 meses, correr 5 km e tirar o projeto da gaveta.')
  returning id into n_idea;

  -- Conversa de exemplo no Registrar (R$ com espaço que não quebra, como o app)
  insert into public.chat_messages (user_id, role, content, entity_type, entity_id, created_at) values
    (uid, 'user', 'uber 23,90 ontem', null, null, now() - interval '26 hours'),
    (uid, 'assistant',
     'Registrei: Despesa de R$' || chr(160) || '23,90 · Transporte · Conta principal · '
       || to_char(today - 1, 'DD/MM'),
     'transaction', t_ride, now() - interval '26 hours' + interval '1 second'),
    (uid, 'user', 'lembrar de ligar para a família amanhã 19h', null, null, now() - interval '3 hours'),
    (uid, 'assistant',
     'Lembrete criado: Ligar para a família · ' || to_char(today + 1, 'DD/MM') || ' às 19:00',
     'task', r_call, now() - interval '3 hours' + interval '1 second'),
    (uid, 'user', 'anotar: metas do próximo ano', null, null, now() - interval '2 hours'),
    (uid, 'assistant', 'Nota salva no bloco de notas.', 'note', n_idea,
     now() - interval '2 hours' + interval '1 second'),
    (uid, 'user', 'hoje tomei um café na padaria R$ 12,50', null, null, now() - interval '1 hour'),
    (uid, 'assistant',
     'Registrei: Despesa de R$' || chr(160) || '12,50 · Alimentação fora · Conta principal · hoje',
     'transaction', t_coffee, now() - interval '1 hour' + interval '1 second');

  -- Saldo de hoje de cada conta (o saldo é calculado; ajusta só o inicial)
  update public.accounts a
  set initial_balance = v.target - b.balance
  from public.v_account_balances b,
       (values (acc_main, 1124260::bigint), (acc_reserve, 1980000::bigint),
               (acc_wallet, 18650::bigint), (acc_invest, 1345000::bigint)) as v(id, target)
  where b.account_id = a.id and v.id = a.id;

  -- Sessões antigas de visitantes não precisam ficar guardadas
  begin
    delete from auth.sessions where user_id = uid and created_at < now() - interval '2 days';
  exception when others then
    null;
  end;

  return 'Demonstração pronta: dados de ' || to_char(today, 'DD/MM/YYYY') || '.';
end;
$$;

revoke execute on function private.reset_demo(date) from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 3. Refazer os dados todo dia (00:05 de Brasília), se houver pg_cron
-- ---------------------------------------------------------------------
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('kairos-demo-reset', '5 3 * * *', 'select private.reset_demo();');
  else
    raise notice 'Ative a extensão pg_cron (Database > Extensions) e rode este arquivo de novo para os dados se renovarem sozinhos.';
  end if;
end;
$$;

select private.reset_demo() as resultado;
