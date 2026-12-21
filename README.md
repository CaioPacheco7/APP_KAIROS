<p align="center">
  <img src="docs/logo.png" alt="KAIROS" width="420">
</p>

<p align="center">
  <strong>Finanças, rotina e objetivos em um só lugar.</strong><br>
  Entenda onde você está, organize o que importa e decida para onde quer ir.
</p>

<p align="center">
  <a href="https://github.com/CaioPacheco7/APP_KAIROS/actions/workflows/ci.yml"><img src="https://github.com/CaioPacheco7/APP_KAIROS/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licen%C3%A7a-MIT-blue" alt="Licença MIT"></a>
</p>

## Demonstração

**Acesse:** _[link do deploy]_

Na tela de entrada, toque em **Entrar como visitante**: sem cadastro, com dados fictícios e somente leitura.

## Telas

<!-- Para incluir um GIF do registro rápido: salve em docs/screenshots/registro.gif e descomente.
<p align="center"><img src="docs/screenshots/registro.gif" alt="Registro rápido por texto" width="860"></p>
-->

<p align="center"><img src="docs/screenshots/01-inicio.jpg" alt="Início: saldo, limite de hoje, saúde do mês e hábitos" width="860"></p>

| Visão geral das finanças | Cartões e faturas |
|---|---|
| <img src="docs/screenshots/02-financas.jpg" alt="Saldo, entradas, saídas e gastos por mês"> | <img src="docs/screenshots/03-cartoes.jpg" alt="Faturas, limite e parcelas"> |
| **Registro rápido por texto** | **Tema noturno** |
| <img src="docs/screenshots/04-registro-rapido.jpg" alt="A frase uber 23,90 ontem vira um gasto de transporte"> | <img src="docs/screenshots/07-tema-escuro.jpg" alt="Meu mês no tema noturno"> |

<p align="center">
  <img src="docs/screenshots/05-celular-inicio.jpg" alt="Início no celular" width="260">
  &nbsp;&nbsp;
  <img src="docs/screenshots/06-celular-habitos.jpg" alt="Hábitos no celular" width="260">
</p>

## Funcionalidades

### Finanças

- **Visão geral:** saldo total, entradas, saídas, quanto dá para gastar por dia e a evolução dos últimos meses.
- **Meu mês:** salário e contas fixas que se repetem, marcação de "Paguei", semáforo de saúde financeira e orçamento por categoria.
- **Transações:** receitas, despesas e transferências, com filtros por mês, tipo, conta e categoria.
- **Contas:** saldos calculados e reserva de emergência medida em meses.
- **Cartões:** faturas por vencimento, compras parceladas, limite contando as parcelas futuras e pagamento de fatura.
- **Planejar:** simuladores para conquistar algo ou sair de uma dívida, com planos salvos e progresso.

### Rotina

- **Hábitos:** por dia da semana, com sequência, força do hábito (não zera com uma falta) e mapa do ano.
- **Tarefas e lembretes:** com prazo, prioridade e lembretes fixos que avisam no celular.
- **Notas:** um bloco de notas simples, com notas fixadas.

### Registro rápido

Escreva do seu jeito, na busca do topo (`Ctrl K`) ou na tela **Registrar**:

| Você escreve | O KAIROS entende |
|---|---|
| `uber 23,90 ontem` | despesa de R$ 23,90 em Transporte, com a data de ontem |
| `recebi 3000 de salário` | receita de R$ 3.000,00 |
| `tarefa: renovar CNH até 20/12` | tarefa com prazo |
| `lembrar de pagar a luz amanhã 9h` | lembrete com horário |

### No app inteiro

Instala no celular como aplicativo, envia notificações, tem tema claro e noturno, permite ocultar os valores da tela e avisa quando a internet cai. O acesso é por login do Google, restrito a e-mails autorizados.

## Stack

![Next.js](https://img.shields.io/badge/Next.js-16-000000?logo=nextdotjs&logoColor=white)
![React](https://img.shields.io/badge/React-19-20232A?logo=react&logoColor=61DAFB)
![TypeScript](https://img.shields.io/badge/TypeScript-5-3178C6?logo=typescript&logoColor=white)
![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS-4-06B6D4?logo=tailwindcss&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Auth-3FCF8E?logo=supabase&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-RLS-4169E1?logo=postgresql&logoColor=white)
![Vitest](https://img.shields.io/badge/Vitest-4-6E9F18?logo=vitest&logoColor=white)
![Vercel](https://img.shields.io/badge/Vercel-deploy-000000?logo=vercel&logoColor=white)
![PWA](https://img.shields.io/badge/PWA-Web_Push-5A0FC8?logo=pwa&logoColor=white)

Interface com Base UI e shadcn/ui, gráficos com Recharts e animações com GSAP. As fotos são do Unsplash ([créditos](public/photos/CREDITS.md)).

## Decisões técnicas

**Dinheiro em centavos.** Todo valor é um inteiro (`bigint` no banco). Não há ponto flutuante em nenhuma soma, e a conversão de "1.234,56" fica em um só lugar, com testes ([money.ts](src/lib/money.ts)).

**Saldos são calculados, nunca armazenados.** O saldo de cada conta sai de uma view sobre as transações; a fatura do cartão nem é uma tabela, é a soma das compras do mês de vencimento. Não existe número "guardado" para ficar dessincronizado.

**A segurança está no banco (RLS).** Toda tabela tem `user_id` e políticas de Row Level Security; as views usam `security_invoker`; chaves estrangeiras compostas `(id, user_id)` impedem um registro de apontar para o dado de outra pessoa; e um gatilho recusa cadastro de e-mail fora da lista.

**Frases interpretadas sem IA.** O registro rápido é um conjunto de regras em TypeScript puro ([parse.ts](src/lib/capture/parse.ts)): previsível, testável, sem custo por uso, com prévia enquanto se digita e sem enviar o texto a terceiros.

**Cache Components.** Com o Next.js 16, a casca de cada página é pré-renderizada e os dados do usuário chegam por streaming; cada tela tem o seu esqueleto de carregamento.

**PWA com notificações push.** Manifesto, service worker e chaves VAPID. O banco agenda o disparo (`pg_cron`), marca a entrega antes de enviar (cada horário avisa uma vez só) e exige um segredo que fica fora da API.

**Demonstração somente leitura de verdade.** O visitante recebe uma sessão real e poderia chamar a API direto, então o bloqueio não está na tela: gatilhos no banco recusam qualquer escrita dessa conta ([demo.sql](supabase/demo/demo.sql)). Um teste sobe um Postgres em memória, aplica as migrations e tenta gravar em todas as tabelas.

Regras de negócio e modelo de dados: [documento de produto](docs/KAIROS_documento_de_produto.md). Guia visual: [DESIGN.md](docs/DESIGN.md).

## Como rodar os testes

```bash
npm install
npm test        # Vitest: dinheiro, datas, cartões, interpretador e as regras do banco da demonstração
npm run lint
npm run build
```

Os testes não precisam de Supabase nem de variáveis de ambiente. O [GitHub Actions](.github/workflows/ci.yml) roda lint, testes e build a cada push e pull request.

## Rodando localmente

Você vai precisar do Node 22 e de um projeto no [Supabase](https://supabase.com) (o plano grátis basta).

1. Instale as dependências:

   ```bash
   npm install
   ```

2. No **SQL Editor** do Supabase, rode **em ordem** os 7 arquivos de [`supabase/migrations/`](supabase/migrations):

   | # | Arquivo | O que cria |
   |---|---|---|
   | 1 | `20261113000000_fase1_nucleo_financeiro.sql` | perfis, contas, categorias, transações e lista de e-mails |
   | 2 | `20261113120000_chat_e_rotina.sql` | registro rápido, tarefas e notas |
   | 3 | `20261114090000_entrevista_e_contas_fixas.sql` | entrevista inicial e contas fixas |
   | 4 | `20261114150000_planos_e_metas.sql` | planos e metas |
   | 5 | `20261115090000_habitos.sql` | hábitos |
   | 6 | `20261127090000_cartoes_e_orcamento.sql` | cartões, faturas e orçamento |
   | 7 | `20261128090000_lembretes_e_ajustes.sql` | lembretes fixos e notificações |

3. Copie `.env.example` para `.env.local` e preencha a URL e a publishable key do projeto.
4. Ative o provedor Google em *Authentication → Providers* e cadastre `http://localhost:3000/auth/callback` nas URLs de redirecionamento.
5. Libere o seu e-mail (o app só aceita e-mails da lista):

   ```sql
   insert into public.allowed_emails (email) values ('seu@email.com');
   ```

6. Inicie e abra <http://localhost:3000>:

   ```bash
   npm run dev
   ```

### Opcional: modo demonstração

O passo a passo do botão **Entrar como visitante** está em [supabase/demo/README.md](supabase/demo/README.md). Com a demonstração no ar, os prints acima se renovam com:

```bash
npm install --no-save playwright-core
node scripts/prints.mjs https://seu-deploy.vercel.app
```

### Opcional: notificações no celular

1. Gere as chaves com `npx web-push generate-vapid-keys` e preencha `NEXT_PUBLIC_VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY` e `PUSH_SECRET` (um texto longo e aleatório) no deploy.
2. No SQL Editor, com o endereço público do app (o banco não alcança o seu `localhost`):

   ```sql
   insert into private.settings (key, value) values ('push_secret', 'SEU_PUSH_SECRET')
   on conflict (key) do update set value = excluded.value;

   create extension if not exists pg_cron;
   create extension if not exists pg_net;

   select cron.schedule('kairos-lembretes', '* * * * *', $$
     select net.http_post(
       url := 'https://SEU-DEPLOY/api/lembretes/disparar',
       headers := '{"Authorization": "Bearer SEU_PUSH_SECRET"}'::jsonb
     );
   $$);
   ```
