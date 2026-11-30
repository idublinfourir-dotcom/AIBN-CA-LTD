begin;

-- Take away the table privileges anon, authenticated and service_role still
-- held on every public table (found read-only on 30 Nov 2026: TRUNCATE,
-- REFERENCES and TRIGGER on all 14 tables, plus MAINTAIN, which
-- information_schema does not list). They came from the default privileges
-- for tables postgres creates (anon=Dxtm), so each new table got them too.
-- TRUNCATE ignores RLS, so it is the one that matters.
--
-- Nothing in the app needs them: it never uses the Data API (AGENTS.md,
-- "Table grants and the Data API") and the pg connection logs in as postgres,
-- the owner of every table. supabase_auth_admin keeps SELECT on profiles,
-- which the custom_access_token_hook needs.
--
-- Re-runnable. Apply with:
--   node scripts/db-migrate.mjs db/migrations/20261130c_revoke_public_table_grants.sql

revoke all on all tables in schema public from anon, authenticated, service_role;
alter default privileges for role postgres in schema public
  revoke all on tables from anon, authenticated, service_role;
grant select on public.profiles to supabase_auth_admin;

commit;
