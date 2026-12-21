-- =====================================================================
-- KAIROS · Desliga o modo demonstração (desfaz o demo.sql).
-- Depois de rodar, apague o usuário visitante em Authentication > Users.
-- =====================================================================

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'kairos-demo-reset';
  end if;
end;
$$;

drop trigger if exists demo_keep_login on auth.users;

do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('drop trigger if exists demo_read_only on public.%I', t);
  end loop;
end;
$$;

delete from public.allowed_emails where email = private.demo_email();

drop function if exists public.is_demo_account();
drop function if exists private.reset_demo(date);
drop function if exists private.demo_invoice_month(date, int, int);
drop function if exists private.keep_demo_login();
drop function if exists private.block_demo_writes();
drop function if exists private.demo_email();
drop table if exists private.demo_users;
