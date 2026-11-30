begin;

-- Part 1 of 2 for the November 2026 rates (part 2: 20261130b_november_rates.sql).
--
-- Adds mortgage_products.min_loan: the smallest loan a rate is offered on
-- (High Value rates from €250,000 or €300,000). Null means any loan.
--
-- Safe to apply before the code ships: the current code does not read the
-- column. The new code does (app/lib/mortgage-data.ts, /admin/mortgage-rates),
-- so apply this BEFORE the code that reads it is deployed; without it the
-- loader falls back to the code snapshot on every request and the admin
-- mortgage page fails. Re-runnable.
--
-- Apply with: node scripts/db-migrate.mjs db/migrations/20261130a_mortgage_min_loan.sql

alter table mortgage_products add column if not exists min_loan numeric(10,2) check (min_loan > 0);

commit;
