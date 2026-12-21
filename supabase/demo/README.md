# Modo demonstração

Cria o botão **Entrar como visitante**: uma conta com dados fictícios (contas, cartões, transações, contas fixas, orçamento, planos, tarefas, hábitos e notas), **somente leitura** e refeita todo dia.

É opcional e não é uma migration. Sem as variáveis `DEMO_EMAIL` e `DEMO_PASSWORD`, o botão não aparece e o app continua igual.

## Ligar

Antes: as 7 migrations aplicadas e, para os dados se renovarem sozinhos, a extensão `pg_cron` ativa (*Database → Extensions*).

1. **SQL Editor:** rode o arquivo [`demo.sql`](demo.sql) inteiro. No fim ele avisa que falta criar o usuário.
2. **Authentication → Users → Add user → Create new user:** e-mail `visitante@kairos.example`, uma senha longa gerada só para isso e **Auto Confirm User** marcado.
3. **SQL Editor:** `select private.reset_demo();` (responde "Demonstração pronta").
4. **Authentication → Sign In / Providers:** confira que o provedor **Email** está ativo (vem ativo por padrão).
5. **Na hospedagem** (Vercel → Settings → Environment Variables): `DEMO_EMAIL` e `DEMO_PASSWORD`. Sem o prefixo `NEXT_PUBLIC_`. Depois faça um novo deploy.

## Como fica protegido

- Toda tabela ganha um gatilho que recusa inserir, alterar ou apagar quando quem pede é o visitante, inclusive por chamada direta à API.
- A senha e o e-mail do visitante não mudam pela API de login.
- As outras contas não são afetadas; a RLS continua isolando os dados de cada um.
- O app só deixa o visitante entrar se o banco confirmar que todas as tabelas estão travadas. **Depois de uma migration que crie tabela, rode o `demo.sql` de novo.**
- `reset_demo` apaga e recria os dados. Por isso ela se recusa a usar uma conta que já tenha dados e não seja de demonstração.

## Trocar a senha

Pelo painel a senha também fica travada. Rode `delete from private.demo_users;`, troque a senha, atualize `DEMO_PASSWORD` e rode `select private.reset_demo();`.

## Desligar

Remova as variáveis na hospedagem, rode [`remover.sql`](remover.sql) no SQL Editor e apague o usuário em *Authentication → Users*.
