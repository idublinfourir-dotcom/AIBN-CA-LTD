-- Contact form submissions ("UserCollection" in Mongo terms = a table here).
-- Re-runnable: "if not exists" means running the migration twice is safe.
create table if not exists enquiries (
  id          bigint generated always as identity primary key,
  name        text        not null,
  email       text        not null,
  company     text,
  service     text,
  message     text        not null,
  created_at  timestamptz not null default now()
);

-- Speeds up "newest first" listing in the dashboard / admin.
create index if not exists enquiries_created_at_idx on enquiries (created_at desc);

-- Triage state for the admin inbox: new → in_progress → resolved.
-- "if not exists" keeps the migration re-runnable on databases created
-- before the column was introduced.
alter table enquiries add column if not exists status text not null default 'new'
  check (status in ('new', 'in_progress', 'resolved'));

-- Links an enquiry to the client account that owns it (null for guest/
-- pre-signup submissions). A verified auth callback may claim matching guest
-- rows; portal reads and writes use this id exclusively.
alter table enquiries add column if not exists user_id uuid;

-- Chat read tracking: when each side last opened the thread. A thread is
-- "unread" for a side when the other side has posted since this timestamp
-- (null = never opened → unread). Replaces the old new/in_progress/resolved
-- triage as the inbox signal.
alter table enquiries add column if not exists admin_last_read_at  timestamptz;
alter table enquiries add column if not exists client_last_read_at timestamptz;

-- ── Enquiry chat ────────────────────────────────────────────────────────────
-- Two-way conversation on an enquiry: the client (portal) and admin (inbox)
-- exchange messages, all stored here. The enquiry's original `message` column
-- is the first line of the thread; every reply after that is a row below.
create table if not exists enquiry_messages (
  id             bigint generated always as identity primary key,
  enquiry_id     bigint not null references enquiries (id) on delete cascade,
  -- Which side wrote it. 'client' shows left in the portal / right in admin.
  sender         text not null check (sender in ('admin', 'client')),
  -- The auth user who sent it (null tolerated for older/guest rows).
  sender_user_id uuid,
  body           text not null constraint enquiry_messages_body_length_check
                   check (char_length(body) <= 4000),
  created_at     timestamptz not null default now()
);

-- Thread read in chronological order, scoped to one enquiry.
create index if not exists enquiry_messages_thread_idx
  on enquiry_messages (enquiry_id, created_at asc);

-- Upgrade path: enforce the cap for new writes without rejecting a migration
-- because of any oversized historical row.
do $$ begin
  if not exists (
    select 1 from pg_constraint
     where conrelid = 'public.enquiry_messages'::regclass
       and conname = 'enquiry_messages_body_length_check'
  ) then
    alter table public.enquiry_messages
      add constraint enquiry_messages_body_length_check
      check (char_length(body) <= 4000) not valid;
  end if;
end $$;

-- ── Ireland mortgage comparison ─────────────────────────────────────────────
-- Lender rate products shown on /personal/mortgage, editable in /admin/mortgage-rates
-- so a repricing never needs a code deploy. Seeded below only when empty.

create table if not exists mortgage_products (
  id           bigint generated always as identity primary key,
  lender       text not null,
  name         text not null,
  rate_type    text not null check (rate_type in
    ('variable','fixed-1','fixed-2','fixed-3','fixed-4','fixed-5','fixed-7','fixed-10','fixed-full')),
  rate_percent numeric(5,2) not null check (rate_percent >= 0 and rate_percent < 100),
  aprc_percent numeric(5,2) not null check (aprc_percent >= 0 and aprc_percent < 100),
  max_ltv      numeric(4,3) not null default 0.9 check (max_ltv > 0 and max_ltv <= 1),
  green        boolean not null default false,
  cashback     text,
  -- Variable rate the loan rolls to when the fixed period ends. Null → the
  -- product rate is quoted for the whole term (variables, full-term fixed).
  revert_rate_percent numeric(5,2) check (revert_rate_percent > 0 and revert_rate_percent < 100),
  -- Structured cashback: % of the loan at drawdown and/or a flat € amount.
  -- The free-text `cashback` column stays as the badge/narrative.
  cashback_percent    numeric(5,2) check (cashback_percent > 0 and cashback_percent < 100),
  cashback_flat       numeric(10,2) check (cashback_flat > 0),
  -- Longer offer description shown in the calculator's per-product details.
  details      text,
  -- Which buyer types may use the product: first-time / trading-up / switch / investment.
  audience     text[] not null default '{first-time,trading-up,switch}',
  active       boolean not null default true,
  updated_at   timestamptz not null default now()
);

-- Upgrade path for databases created before the revert-rate / cashback fields.
alter table mortgage_products add column if not exists revert_rate_percent numeric(5,2) check (revert_rate_percent > 0 and revert_rate_percent < 100);
alter table mortgage_products add column if not exists cashback_percent    numeric(5,2) check (cashback_percent > 0 and cashback_percent < 100);
alter table mortgage_products add column if not exists cashback_flat       numeric(10,2) check (cashback_flat > 0);
alter table mortgage_products add column if not exists details             text;
-- Smallest loan a rate is offered on (High Value rates). Null = any loan.
alter table mortgage_products add column if not exists min_loan            numeric(10,2) check (min_loan > 0);

-- Allow 1-year fixed products (constraint predates the fixed-1 rate type).
alter table mortgage_products drop constraint if exists mortgage_products_rate_type_check;
alter table mortgage_products add constraint mortgage_products_rate_type_check check (rate_type in
  ('variable','fixed-1','fixed-2','fixed-3','fixed-4','fixed-5','fixed-7','fixed-10','fixed-full'));

-- Central Bank policy numbers + the "rates as of" label. Single row (id = 1).
create table if not exists mortgage_settings (
  id                  smallint primary key default 1 check (id = 1),
  rates_as_of         text not null,
  lti_first_time      numeric(4,2) not null default 4.0,
  lti_trading_up      numeric(4,2) not null default 3.5,
  max_ltv_owner       numeric(4,3) not null default 0.9,
  max_ltv_investment  numeric(4,3) not null default 0.7,
  max_age_at_end      int not null default 70,
  -- Longest term lenders offer: residential vs buy-to-let/investment.
  max_term_owner      int not null default 35,
  max_term_investment int not null default 25,
  updated_at          timestamptz not null default now()
);

-- Upgrade path for databases created before the per-type term caps existed.
alter table mortgage_settings add column if not exists max_term_owner      int not null default 35;
alter table mortgage_settings add column if not exists max_term_investment int not null default 25;

insert into mortgage_settings (id, rates_as_of)
values (1, 'November 2026')
on conflict (id) do nothing;

-- Seed the November 2026 snapshot (LENDER_PRODUCTS in app/lib/ireland-mortgage.ts,
-- generated, not typed), only when the table is empty (re-runnable). Live rows
-- since then are edited in /admin/mortgage-rates; see db/migrations/20261130b_*.
-- Casts: a VALUES column that is null on every row is typed text otherwise.
insert into mortgage_products
  (lender, name, rate_type, rate_percent, aprc_percent, max_ltv, green, cashback,
   revert_rate_percent, cashback_percent, cashback_flat, min_loan, details, audience)
select lender, name, rate_type, rate_percent, aprc_percent, max_ltv, green, cashback::text,
       revert_rate_percent::numeric, cashback_percent::numeric, cashback_flat::numeric,
       min_loan::numeric, details::text, audience::text[]
from (values
  ('Haven (AIB Group)', '4 Year Fixed', 'fixed-4', 3.2, 3.9, 0.9, true, null, 4.15, null, null, null, 'Green rate for homes rated BER B3 or better. Rolls to Haven''s variable rate (4.15% above 80% loan-to-value).', '{first-time,trading-up,switch}'),
  ('AIB', '5 Year Fixed', 'fixed-5', 3.4, 3.97, 0.9, true, null, 4.15, null, null, null, 'Green rate for homes rated BER A1 to B3. 3.40% above 80% loan-to-value; 3.30% from 50% to 80%, 3.20% at 50% or less. APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '2 Year Fixed', 'fixed-2', 3.35, 4.11, 0.9, true, null, 4.15, null, null, null, 'Green rate for homes rated BER A1 to B3. 3.35% above 80% loan-to-value; 3.25% from 50% to 80%, 3.15% at 50% or less. APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '1 Year Fixed', 'fixed-1', 3.5, 4.19, 0.9, false, null, 4.15, null, null, null, '3.50% above 80% loan-to-value; 3.40% from 50% to 80%, 3.30% at 50% or less. Rolls to AIB''s LTV variable rate (4.15% above 80% loan-to-value). APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '2 Year Fixed', 'fixed-2', 3.55, 4.14, 0.9, false, null, 4.15, null, null, null, '3.55% above 80% loan-to-value; 3.45% from 50% to 80%, 3.35% at 50% or less. Rolls to AIB''s LTV variable rate (4.15% above 80% loan-to-value). APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '3 Year Fixed', 'fixed-3', 3.7, 4.14, 0.9, false, null, 4.15, null, null, null, '3.70% above 80% loan-to-value; 3.60% from 50% to 80%, 3.50% at 50% or less. Rolls to AIB''s LTV variable rate (4.15% above 80% loan-to-value). APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '4 Year Fixed', 'fixed-4', 3.75, 4.12, 0.9, false, null, 4.15, null, null, null, '3.75% above 80% loan-to-value; 3.65% from 50% to 80%, 3.55% at 50% or less. Rolls to AIB''s LTV variable rate (4.15% above 80% loan-to-value). APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '5 Year Fixed', 'fixed-5', 3.85, 4.13, 0.9, false, null, 4.15, null, null, null, '3.85% above 80% loan-to-value; 3.75% from 50% to 80%, 3.65% at 50% or less. Rolls to AIB''s LTV variable rate (4.15% above 80% loan-to-value). APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '7 Year Fixed', 'fixed-7', 4.05, 4.19, 0.9, false, null, 4.15, null, null, null, '4.05% above 80% loan-to-value; 3.95% from 50% to 80%, 3.85% at 50% or less. Rolls to AIB''s LTV variable rate (4.15% above 80% loan-to-value). APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '10 Year Fixed', 'fixed-10', 4.2, 4.27, 0.9, false, null, 4.15, null, null, null, '4.20% above 80% loan-to-value; 4.10% from 50% to 80%, 4.00% at 50% or less. Rolls to AIB''s LTV variable rate (4.15% above 80% loan-to-value). APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('AIB', '4 Year Fixed (High Value)', 'fixed-4', 3.25, 3.97, 0.9, false, null, 4.15, null, null, 250000, 'Higher Value rate for loans of €250,000 or more. 3.25% above 80% loan-to-value; 3.20% from 50% to 80%, 3.15% at 50% or less. Rolls to AIB''s LTV variable rate (4.15% above 80% loan-to-value). APRC on a 30-year term.', '{first-time,trading-up,switch}'),
  ('Haven (AIB Group)', '1 Year Fixed', 'fixed-1', 3.55, 4.2, 0.9, false, null, 4.15, null, null, null, 'Same rate at every loan-to-value. Rolls to Haven''s variable rate (4.15% above 80% loan-to-value). APRC on a €100,000 loan over 20 years.', '{first-time,trading-up,switch}'),
  ('Haven (AIB Group)', '2 Year Fixed', 'fixed-2', 3.6, 4.2, 0.9, false, null, 4.15, null, null, null, 'Same rate at every loan-to-value. Rolls to Haven''s variable rate (4.15% above 80% loan-to-value). APRC on a €100,000 loan over 20 years.', '{first-time,trading-up,switch}'),
  ('Haven (AIB Group)', '3 Year Fixed', 'fixed-3', 3.75, 4.2, 0.9, false, null, 4.15, null, null, null, 'Same rate at every loan-to-value. Rolls to Haven''s variable rate (4.15% above 80% loan-to-value). APRC on a €100,000 loan over 20 years.', '{first-time,trading-up,switch}'),
  ('Haven (AIB Group)', '5 Year Fixed', 'fixed-5', 3.9, 4.2, 0.9, false, null, 4.15, null, null, null, 'Same rate at every loan-to-value. Rolls to Haven''s variable rate (4.15% above 80% loan-to-value). APRC on a €100,000 loan over 20 years.', '{first-time,trading-up,switch}'),
  ('Haven (AIB Group)', '7 Year Fixed', 'fixed-7', 4.1, 4.3, 0.9, false, null, 4.15, null, null, null, 'Same rate at every loan-to-value. Rolls to Haven''s variable rate (4.15% above 80% loan-to-value). APRC on a €100,000 loan over 20 years.', '{first-time,trading-up,switch}'),
  ('Haven (AIB Group)', '10 Year Fixed', 'fixed-10', 4.25, 4.4, 0.9, false, null, 4.15, null, null, null, 'Same rate at every loan-to-value. Rolls to Haven''s variable rate (4.15% above 80% loan-to-value). APRC on a €100,000 loan over 20 years.', '{first-time,trading-up,switch}'),
  ('Avant Money', '3 Year Fixed', 'fixed-3', 3.7, 3.97, 0.9, false, '2% cashback', 3.95, 2, null, null, '3.70% above 80% loan-to-value; 3.45% at 80% or less. Rolls to a follow-on variable rate of 3.95% (3.75% at 70% loan-to-value or less). 2% cashback on drawdowns in 2026.', '{first-time,trading-up,switch}'),
  ('Avant Money', '4 Year Fixed', 'fixed-4', 3.7, 3.94, 0.9, false, '2% cashback', 3.95, 2, null, null, '3.70% above 80% loan-to-value; 3.40% at 80% or less. Rolls to a follow-on variable rate of 3.95% (3.75% at 70% loan-to-value or less). 2% cashback on drawdowns in 2026.', '{first-time,trading-up,switch}'),
  ('Avant Money', '5 Year Fixed', 'fixed-5', 3.7, 3.92, 0.9, false, '2% cashback', 3.95, 2, null, null, '3.70% above 80% loan-to-value; 3.45% at 80% or less. Rolls to a follow-on variable rate of 3.95% (3.75% at 70% loan-to-value or less). 2% cashback on drawdowns in 2026.', '{first-time,trading-up,switch}'),
  ('Avant Money', '7 Year Fixed', 'fixed-7', 3.95, 4.05, 0.9, false, '2% cashback', 3.95, 2, null, null, '3.95% above 80% loan-to-value; 3.80% at 80% or less. Rolls to a follow-on variable rate of 3.95% (3.75% at 70% loan-to-value or less). 2% cashback on drawdowns in 2026.', '{first-time,trading-up,switch}'),
  ('Avant Money', '10 Year Fixed', 'fixed-10', 3.95, 4.05, 0.9, false, '2% cashback', 3.95, 2, null, null, '3.95% above 80% loan-to-value; 3.80% at 80% or less. Rolls to a follow-on variable rate of 3.95% (3.75% at 70% loan-to-value or less). 2% cashback on drawdowns in 2026.', '{first-time,trading-up,switch}'),
  ('Avant Money', '4 Year Fixed (High Value)', 'fixed-4', 3.6, 3.9, 0.9, false, null, 3.95, null, null, 300000, 'High Value Mortgage for loans of €300,000 or more; no cashback. 3.60% above 80% loan-to-value; 3.30% from 60% to 80%, 3.20% at 60% or less. Rolls to a follow-on variable rate of 3.95% (3.75% at 70% loan-to-value or less).', '{first-time,trading-up,switch}'),
  ('Avant Money', 'Full-term Fixed', 'fixed-full', 3.8, 3.88, 0.9, false, '1% cashback', null, 1, null, null, 'The One Mortgage: fixed for the whole term. 3.80% above 80% loan-to-value; 3.40% at 80% or less (APRC 3.47% over 30 years). 1% cashback on drawdowns in 2026.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', '2 Year Fixed', 'fixed-2', 4.1, 4.2, 0.9, false, '2% cashback', 4.15, 2, null, null, 'Priced by the home''s BER: 4.10% is the BER G rate; BER A is 3.80% and BER-exempt homes pay 4.15%. Cashback Plus pays 2% at drawdown and 1% more after 5 years on qualifying fixed rates.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', '5 Year Fixed', 'fixed-5', 4.2, 4.3, 0.9, false, '2% cashback', 4.15, 2, null, null, 'Priced by the home''s BER: 4.20% is the BER G rate; BER A is 3.90% and BER-exempt homes pay 4.25%. Cashback Plus pays 2% at drawdown and 1% more after 5 years on qualifying fixed rates.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', '1 Year Fixed (High Value)', 'fixed-1', 3.6, 4.2, 0.9, false, null, 4.15, null, null, 250000, 'Priced by the home''s BER: 3.60% is the BER G rate; BER A is 3.30% and BER-exempt homes pay 3.65%. High Value rate for loans of €250,000 or more to buy, build or switch in a home you live in; no cashback. Rolls to the standard variable rate (4.15%) or another fixed rate.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', '3 Year Fixed', 'fixed-3', 4.2, 4.3, 0.9, false, '2% cashback', 4.15, 2, null, null, 'Priced by the home''s BER: 4.20% is the BER G rate; BER A is 3.90% and BER-exempt homes pay 4.25%. Cashback Plus pays 2% at drawdown and 1% more after 5 years on qualifying fixed rates.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', '4 Year Fixed (High Value)', 'fixed-4', 3.4, 3.9, 0.9, false, null, 4.15, null, null, 250000, 'Priced by the home''s BER: 3.40% is the BER G rate; BER A is 3.10% and BER-exempt homes pay 3.45%. High Value rate for loans of €250,000 or more to buy, build or switch in a home you live in; no cashback. Rolls to the standard variable rate (4.15%) or another fixed rate.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', '5 Year Fixed (High Value)', 'fixed-5', 3.7, 4, 0.9, false, null, 4.15, null, null, 250000, 'Priced by the home''s BER: 3.70% is the BER G rate; BER A is 3.40% and BER-exempt homes pay 3.75%. High Value rate for loans of €250,000 or more to buy, build or switch in a home you live in; no cashback. Rolls to the standard variable rate (4.15%) or another fixed rate.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', '7 Year Fixed (High Value)', 'fixed-7', 3.75, 4, 0.9, false, null, 4.15, null, null, 250000, 'Priced by the home''s BER: 3.75% is the BER G rate; BER A is 3.45% and BER-exempt homes pay 3.80%. High Value rate for loans of €250,000 or more to buy, build or switch in a home you live in; no cashback. Rolls to the standard variable rate (4.15%) or another fixed rate.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', '10 Year Fixed', 'fixed-10', 4.5, 4.6, 0.9, false, '2% cashback', 4.15, 2, null, null, 'Priced by the home''s BER: 4.50% is the BER G rate; BER A is 4.20% and BER-exempt homes pay 4.55%. Cashback Plus pays 2% at drawdown and 1% more after 5 years on qualifying fixed rates.', '{first-time,trading-up,switch}'),
  ('PTSB', '3 Year Fixed', 'fixed-3', 4.25, 4.7, 0.9, false, '2% cashback', 4.7, 2, null, null, '4.25% above 80% loan-to-value; 4.05% from 60% to 80%, 3.90% at 60% or less. Green rate for BER A or B homes: 4.05% above 80%. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less). 2% cashback at drawdown.', '{first-time,trading-up,switch}'),
  ('PTSB', '5 Year Fixed', 'fixed-5', 4.1, 4.55, 0.9, false, '2% cashback', 4.7, 2, null, null, '4.10% above 80% loan-to-value; 3.90% from 60% to 80%, 3.75% at 60% or less. Green rate for BER A or B homes: 3.95% above 80%. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less). 2% cashback at drawdown.', '{first-time,trading-up,switch}'),
  ('PTSB', '2 Year Fixed', 'fixed-2', 4.4, 4.78, 0.9, false, '2% cashback', 4.7, 2, null, null, '4.40% above 80% loan-to-value; 4.20% from 60% to 80%, 4.05% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less). 2% cashback at drawdown.', '{first-time,trading-up,switch}'),
  ('PTSB', '4 Year Fixed', 'fixed-4', 3.7, 4.43, 0.9, false, null, 4.7, null, null, null, '3.70% above 80% loan-to-value; 3.45% from 60% to 80%, 3.20% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less). The 2% cashback offer excludes this rate.', '{first-time,trading-up,switch}'),
  ('PTSB', '7 Year Fixed', 'fixed-7', 3.95, 4.36, 0.9, false, '2% cashback', 4.7, 2, null, null, '3.95% above 80% loan-to-value; 3.75% from 60% to 80%, 3.60% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less). 2% cashback at drawdown.', '{first-time,trading-up,switch}'),
  ('PTSB', '3 Year Fixed', 'fixed-3', 4.05, 4.64, 0.9, true, '2% cashback', 4.7, 2, null, null, 'Green rate for BER A or B homes. 4.05% above 80% loan-to-value; 3.85% from 60% to 80%, 3.70% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less). 2% cashback at drawdown.', '{first-time,trading-up,switch}'),
  ('PTSB', '5 Year Fixed', 'fixed-5', 3.95, 4.47, 0.9, true, '2% cashback', 4.7, 2, null, null, 'Green rate for BER A or B homes. 3.95% above 80% loan-to-value; 3.75% from 60% to 80%, 3.60% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less). 2% cashback at drawdown.', '{first-time,trading-up,switch}'),
  ('PTSB', '3 Year Fixed (High Value)', 'fixed-3', 4.05, 4.64, 0.9, false, null, 4.7, null, null, 250000, 'High Value rate for loans of €250,000 or more. PTSB''s page does not say the 2% cashback applies to these rates, so none is counted. 4.05% above 80% loan-to-value; 3.80% from 60% to 80%, 3.70% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less).', '{first-time,trading-up,switch}'),
  ('PTSB', '5 Year Fixed (High Value)', 'fixed-5', 3.95, 4.47, 0.9, false, null, 4.7, null, null, 250000, 'High Value rate for loans of €250,000 or more. PTSB''s page does not say the 2% cashback applies to these rates, so none is counted. 3.95% above 80% loan-to-value; 3.70% from 60% to 80%, 3.60% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less).', '{first-time,trading-up,switch}'),
  ('PTSB', '3 Year Fixed (High Value)', 'fixed-3', 3.95, 4.6, 0.9, true, null, 4.7, null, null, 250000, 'Green rate for BER A or B homes. High Value rate for loans of €250,000 or more. PTSB''s page does not say the 2% cashback applies to these rates, so none is counted. 3.95% above 80% loan-to-value; 3.75% from 60% to 80%, 3.55% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less).', '{first-time,trading-up,switch}'),
  ('PTSB', '5 Year Fixed (High Value)', 'fixed-5', 3.85, 4.42, 0.9, true, null, 4.7, null, null, 250000, 'Green rate for BER A or B homes. High Value rate for loans of €250,000 or more. PTSB''s page does not say the 2% cashback applies to these rates, so none is counted. 3.85% above 80% loan-to-value; 3.65% from 60% to 80%, 3.50% at 60% or less. Rolls to PTSB''s managed variable rate for your loan-to-value (4.70% above 80%, 4.50% from 60% to 80%, 4.40% at 60% or less).', '{first-time,trading-up,switch}'),
  ('ICS Mortgages', '3 Year Fixed', 'fixed-3', 5.95, 5.49, 0.9, false, null, 5.1, null, null, null, '5.95% (APRC 5.49%) above 70% loan-to-value; 5.90% (APRC 5.48%) at 70% or less. Rolls to ICS''s variable rate of 5.10%.', '{first-time,trading-up,switch}'),
  ('ICS Mortgages', '5 Year Fixed', 'fixed-5', 5.95, 5.61, 0.9, false, null, 5.1, null, null, null, '5.95% (APRC 5.61%) above 70% loan-to-value; 5.90% (APRC 5.59%) at 70% or less. Rolls to ICS''s variable rate of 5.10%.', '{first-time,trading-up,switch}'),
  ('ICS Mortgages', 'Variable', 'variable', 5.1, 5.27, 0.9, false, null, null, null, null, null, 'Same rate at every loan-to-value up to 90%.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', 'Standard Variable', 'variable', 4.15, 4.3, 0.9, false, null, null, null, null, null, null, '{first-time,trading-up,switch}'),
  ('AIB', 'LTV Variable', 'variable', 4.15, 4.24, 0.9, false, null, null, null, null, null, '4.15% above 80% loan-to-value; 3.95% from 50% to 80%, 3.75% at 50% or less.', '{first-time,trading-up,switch}'),
  ('Haven (AIB Group)', 'Variable', 'variable', 4.15, 4.3, 0.9, false, null, null, null, null, null, '4.15% above 80% loan-to-value; 3.95% from 50% to 80%, 3.75% at 50% or less.', '{first-time,trading-up,switch}'),
  ('Avant Money', 'Flex Mortgage (variable)', 'variable', 4.33, 4.44, 0.9, false, null, null, null, null, null, '12-month Euribor plus a margin fixed for the life of the loan, reset on the 10th of each month. 4.33% above 80% loan-to-value; 4.13% (APRC 4.23%) at 80% or less. Rate for 10 November to 9 December 2026.', '{first-time,trading-up,switch}'),
  ('Bank of Ireland', 'Buy-to-Let 2 Year Fixed', 'fixed-2', 5.95, 6.3, 0.7, false, '2% cashback', 4.85, 2, null, null, 'Priced by the home''s BER: 5.95% is the BER G rate; BER A is 5.65% and BER-exempt homes pay 6.00%. Rolls to the buy-to-let variable rate of 4.85%. 2% cashback at drawdown on buy-to-let fixed rates.', '{investment}'),
  ('Bank of Ireland', 'Buy-to-Let 5 Year Fixed', 'fixed-5', 6.1, 6.5, 0.7, false, '2% cashback', 4.85, 2, null, null, 'Priced by the home''s BER: 6.10% is the BER G rate; BER A is 5.80% and BER-exempt homes pay 6.15%. Rolls to the buy-to-let variable rate of 4.85%. 2% cashback at drawdown on buy-to-let fixed rates.', '{investment}'),
  ('PTSB', 'Buy-to-Let 3 Year Fixed', 'fixed-3', 5.65, 5.94, 0.7, false, null, 5.55, null, null, null, 'Up to 70% loan-to-value. Rolls to PTSB''s buy-to-let managed variable rate for your loan-to-value at account opening (5.55% above 60%). Minimum loan €40,000.', '{investment}'),
  ('PTSB', 'Buy-to-Let 5 Year Fixed', 'fixed-5', 5.85, 6.06, 0.7, false, null, 5.55, null, null, null, 'Up to 70% loan-to-value. Rolls to PTSB''s buy-to-let managed variable rate for your loan-to-value at account opening (5.55% above 60%). Minimum loan €40,000.', '{investment}'),
  ('PTSB', 'Buy-to-Let Variable', 'variable', 5.55, 5.9, 0.7, false, null, null, null, null, null, '5.55% above 60% loan-to-value; 5.45% from 50% to 60%, 5.30% at 50% or less. Minimum loan €40,000.', '{investment}'),
  ('ICS Mortgages', 'Buy-to-Let Variable', 'variable', 6.05, 6.42, 0.7, false, null, null, null, null, null, 'Individual investors, capital and interest: 6.05% (APRC 6.42%) at 70% loan-to-value or less, 5.95% (APRC 6.31%) at 60% or less. Company investors: APRC 6.45% / 6.35%. Interest-only, Flexi and pension rates differ.', '{investment}')
) as seed(lender, name, rate_type, rate_percent, aprc_percent, max_ltv, green, cashback,
          revert_rate_percent, cashback_percent, cashback_flat, min_loan, details, audience)
where not exists (select 1 from mortgage_products);

-- ── Ireland income tax calculator rates ─────────────────────────────────────
-- One JSONB row per tax year holding the full YearRates config (income tax
-- bands/credits, USC, PRSI, pension relief), editable in /admin/tax-rates so
-- a Budget change never needs a deploy. The hardcoded RATES_<year> configs in
-- app/lib/ireland-income-tax.ts are the fallback when a row is missing or
-- fails validation. JSON has no Infinity: open-ended upper bounds (last USC
-- band, last pension age band) are stored as null.

create table if not exists tax_rates (
  year       smallint primary key,
  rates      jsonb not null,
  updated_at timestamptz not null default now()
);

-- ── Shared editable calculator settings ─────────────────────────────────────
-- One nullable JSONB config per calculator. config may be null when an admin
-- has reviewed the code defaults without overriding them.

create table if not exists calculator_settings (
  key         text primary key,
  config      jsonb,
  reviewed_at timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- CGT has a singleton config plus an independently editable multiplier table.
create table if not exists cgt_settings (
  id          integer primary key default 1 check (id = 1),
  config      jsonb not null,
  updated_at  timestamptz not null default now(),
  reviewed_at timestamptz not null default now()
);

create table if not exists cgt_multipliers (
  year_key   text primary key,
  year_label text not null,
  sort_order integer not null,
  multiplier numeric not null,
  updated_at timestamptz not null default now()
);

-- Best-effort history for every admin rate change.
create table if not exists rate_audit (
  id         bigint generated always as identity primary key,
  area       text not null,
  action     text not null,
  summary    text,
  details    jsonb,
  changed_by text,
  changed_at timestamptz not null default now()
);

-- Shared, server-side fixed-window throttling for public actions. Identifiers
-- are SHA-256 hashes; raw email addresses and IPs are never stored.
create table if not exists request_rate_limits (
  action       text not null,
  key_hash     text not null,
  window_start timestamptz not null,
  count        integer not null default 1 check (count > 0),
  primary key (action, key_hash, window_start)
);

create index if not exists request_rate_limits_window_idx
  on request_rate_limits (window_start);

-- ── Auth: profiles, roles and the admin allow-list ──────────────────────────
-- Tracks what is live in Supabase (originally created in the dashboard SQL
-- editor). Re-runnable. One profile row per auth.users row; `role` drives the
-- /admin vs /portal split (see app/lib/supabase/guards.ts).

create table if not exists public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  email      text,
  full_name  text,
  role       text not null default 'client' check (role in ('client', 'admin')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

-- Security-definer helper lives outside `public` so PostgREST never exposes it.
create schema if not exists private;

create or replace function private.is_admin()
returns boolean
language sql
security definer
set search_path to 'public'
as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

-- Users read their own profile; admins read all.
drop policy if exists profiles_select_own_or_admin on public.profiles;
create policy profiles_select_own_or_admin on public.profiles
  for select using (auth.uid() = id or private.is_admin());

-- The auth server needs to read roles when stamping JWT claims (token hook).
drop policy if exists auth_admin_read_roles on public.profiles;
create policy auth_admin_read_roles on public.profiles
  for select to supabase_auth_admin using (true);

-- Creates the profile row on signup. THE ADMIN ADDRESS LIVES HERE: the single
-- email compared in the `case` below becomes an admin from its first login and
-- every other account is a client. Change it with a migration. An account that
-- already exists also needs its row updated:
--   update public.profiles set role = 'admin' where lower(email) = '<email>';
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
begin
  insert into public.profiles (id, email, full_name, role)
  values (
    new.id,
    new.email,
    new.raw_user_meta_data->>'full_name',
    case when lower(new.email) = 'fineanswer2025@gmail.com'
         then 'admin' else 'client' end
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Reconcile the current and former allow-list addresses.
-- Existing JWTs may retain their old claim until refreshed, but every
-- privileged server guard reads the role from this table.
update public.profiles
   set role = case
     when lower(email) = 'fineanswer2025@gmail.com' then 'admin'
     else 'client'
   end
 where lower(email) in (
   'fineanswer2025@gmail.com',
   'idublinfourir@gmail.com'
 );

-- Stamps the `user_role` claim into every JWT so the app can authorise from
-- the locally-verified token. Must also be enabled in the Supabase dashboard:
-- Authentication → Hooks → Custom Access Token → this function.
create or replace function public.custom_access_token_hook(event jsonb)
returns jsonb
language plpgsql
stable
set search_path to ''
as $$
declare
  claims jsonb := coalesce(event -> 'claims', '{}'::jsonb);
  v_role text;
begin
  begin
    select role into v_role
      from public.profiles
     where id = (event ->> 'user_id')::uuid;
  exception when others then
    v_role := null;
  end;

  claims := jsonb_set(claims, '{user_role}', to_jsonb(coalesce(v_role, 'client')));
  return jsonb_set(event, '{claims}', claims);
end;
$$;

grant execute on function public.custom_access_token_hook to supabase_auth_admin;

-- ── Entrepreneur Toolkits (legacy, no longer written) ───────────────────────
-- The Founders Hub no longer hosts files: the catalogue lives in
-- app/lib/toolkit-content.ts and every copy is emailed by hand (see
-- toolkit_requests below). This table is kept only for the rows already in it
-- and for the toolkit_requests.resource_id foreign key; the app neither reads
-- nor writes it. Do not add an upload path back without agreeing it first.

create table if not exists toolkit_resources (
  id          bigint generated always as identity primary key,
  title       text not null,
  description text,
  category    text not null check (category in
    ('memo','template','tax-form','vat-form','guide','other')),
  file_url    text not null,
  -- Storage object path from the removed upload path; nothing writes it now.
  file_path   text,
  -- Original filename shown on the download button.
  file_name   text,
  -- Accounting framework badge (FRS 102 / FRS 101 / IFRS …); null when N/A.
  framework   text,
  active      boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- Upgrade path for databases created before the framework badge existed.
alter table toolkit_resources add column if not exists framework text;

create index if not exists toolkit_resources_category_idx
  on toolkit_resources (category, created_at desc);

-- ── Public API boundary ──────────────────────────────────────────────────────
-- Application data is server-only and reached through the pg owner connection.
-- RLS with no policy intentionally denies anon/authenticated PostgREST access.
alter table public.enquiries enable row level security;
alter table public.enquiry_messages enable row level security;
alter table public.mortgage_products enable row level security;
alter table public.mortgage_settings enable row level security;
alter table public.tax_rates enable row level security;
alter table public.calculator_settings enable row level security;
alter table public.cgt_settings enable row level security;
alter table public.cgt_multipliers enable row level security;
alter table public.rate_audit enable row level security;
alter table public.request_rate_limits enable row level security;
alter table public.toolkit_resources enable row level security;
-- toolkit_requests belongs in this list too, but it is created further down
-- the file, so its `enable row level security` sits with its own DDL at the
-- bottom. Keep the two in step: every application table is deny-all.

comment on table public.enquiries is
  'Server-only customer enquiries. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.enquiry_messages is
  'Server-only customer conversation data. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.mortgage_products is
  'Server-managed calculator rates. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.mortgage_settings is
  'Server-managed calculator settings. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.tax_rates is
  'Server-managed calculator rates. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.calculator_settings is
  'Server-managed calculator settings. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.cgt_settings is
  'Server-managed CGT settings. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.cgt_multipliers is
  'Server-managed CGT multipliers. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.rate_audit is
  'Server-only rate change history. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.request_rate_limits is
  'Hashed server-side action throttles. RLS deny-all is intentional; pg owner access bypasses RLS.';
comment on table public.toolkit_resources is
  'Legacy toolkit metadata, no longer read or written by the app. RLS deny-all is intentional; pg owner access bypasses RLS.';

-- ── Founders Hub file requests ──────────────────────────────────────────────
-- Someone on /toolkits fills in the request form for a resource. Nothing is
-- sent automatically: a team member reads the request in /admin/toolkits and
-- emails the file over, then marks it sent. The log doubles as a lead list.

create table if not exists toolkit_requests (
  id          bigint generated always as identity primary key,
  -- Legacy column, always null on new rows: the catalogue has no ids and
  -- resource_title holds what the visitor actually asked for.
  resource_id bigint references toolkit_resources (id) on delete set null,
  resource_title text not null,
  name        text not null,
  phone       text not null,
  email       text not null,
  -- Requester's organisation website, stored with its scheme (https://…). The
  -- default only ever catches a deploy running older code (see the 20260731
  -- migration); the app always supplies a real value.
  website     text not null default '(not captured)',
  purpose     text not null,
  -- 'pending' until a team member has emailed the file, then 'sent'.
  status      text not null default 'pending' check (status in ('pending', 'sent')),
  sent_at     timestamptz,
  created_at  timestamptz not null default now()
);

-- Upgrade path from the earlier auto-email version of this table, which had
-- (resource_id not null, email, status sent/failed, error) and no requester
-- details. Safe to re-run.
alter table toolkit_requests add column if not exists resource_title text;
alter table toolkit_requests add column if not exists name    text;
alter table toolkit_requests add column if not exists phone   text;
alter table toolkit_requests add column if not exists purpose text;
alter table toolkit_requests add column if not exists sent_at timestamptz;
alter table toolkit_requests add column if not exists website text not null default '(not captured)';
alter table toolkit_requests drop column if exists error;

do $$ begin
  -- resource_id becomes optional, and must survive its resource being deleted.
  alter table toolkit_requests alter column resource_id drop not null;
  alter table toolkit_requests drop constraint if exists toolkit_requests_resource_id_fkey;
  alter table toolkit_requests add constraint toolkit_requests_resource_id_fkey
    foreign key (resource_id) references toolkit_resources (id) on delete set null;
exception when others then
  raise notice 'toolkit_requests resource_id already relaxed: %', sqlerrm;
end $$;

-- Backfill the new NOT NULLs before enforcing them, so an existing row from the
-- old shape cannot block the migration.
update toolkit_requests set resource_title = coalesce(resource_title, '(unknown)') where resource_title is null;
update toolkit_requests set name    = coalesce(name, '(not captured)')    where name is null;
update toolkit_requests set phone   = coalesce(phone, '(not captured)')   where phone is null;
update toolkit_requests set purpose = coalesce(purpose, '(not captured)') where purpose is null;

do $$ begin
  alter table toolkit_requests alter column resource_title set not null;
  alter table toolkit_requests alter column name    set not null;
  alter table toolkit_requests alter column phone   set not null;
  alter table toolkit_requests alter column purpose set not null;
  alter table toolkit_requests alter column website set not null;
exception when others then
  raise notice 'toolkit_requests not-null tightening skipped: %', sqlerrm;
end $$;

-- Status moves from the old send-result values to fulfilment tracking.
do $$ begin
  update toolkit_requests set status = 'pending' where status not in ('pending', 'sent');
  alter table toolkit_requests drop constraint if exists toolkit_requests_status_check;
  alter table toolkit_requests add constraint toolkit_requests_status_check
    check (status in ('pending', 'sent'));
  alter table toolkit_requests alter column status set default 'pending';
exception when others then
  raise notice 'toolkit_requests status migration skipped: %', sqlerrm;
end $$;

-- Admin list ("newest first"), the pending-first view, and the per-email
-- lookup used for rate limiting.
create index if not exists toolkit_requests_created_at_idx
  on toolkit_requests (created_at desc);
create index if not exists toolkit_requests_email_idx
  on toolkit_requests (lower(email), created_at desc);
create index if not exists toolkit_requests_status_idx
  on toolkit_requests (status, created_at desc);

-- Same public API boundary as the block above, applied here because this table
-- is defined after it. Requester name, phone, email, website and purpose are
-- lead PII: without this, a schema-provisioned environment would expose the
-- whole table to the anon PostgREST role.
alter table public.toolkit_requests enable row level security;

comment on table public.toolkit_requests is
  'Server-only Founders Hub file requests (lead PII). RLS deny-all is intentional; pg owner access bypasses RLS.';

-- ── Failed-send log ─────────────────────────────────────────────────────────
-- Every email the site skipped (no SMTP settings) or the server refused, so
-- /admin can warn about it (app/lib/mail-failures.ts). No recipient, subject
-- or body: `kind` says what it was, `admin_href` points at the enquiry, and
-- `detail` has every address replaced. `environment` (VERCEL_ENV or 'local')
-- keeps dev and preview failures out of the live admin's warning, since all
-- of them share this database.

create table if not exists mail_failures (
  id           bigint generated always as identity primary key,
  kind         text not null,
  reason       text not null,
  detail       text,
  admin_href   text,
  environment  text not null,
  created_at   timestamptz not null default now(),
  dismissed_at timestamptz
);

create index if not exists mail_failures_open_idx
  on mail_failures (environment, created_at desc)
  where dismissed_at is null;

-- Deny-all like every application table above.
alter table public.mail_failures enable row level security;

comment on table public.mail_failures is
  'Server-only log of emails the site failed to send (no addresses or bodies). RLS deny-all is intentional; pg owner access bypasses RLS.';

-- ── Crypto price cache ─────────────────────────────────────────────────────
-- Closing euro prices the crypto calculator fetched from Coinbase or Bitstamp
-- (app/api/crypto-prices/route.ts). A past day's close never changes, so rows
-- are never updated or expired. key is "BTC:2026-03-19". double precision,
-- not numeric, because pg hands numeric back as a string.

create table if not exists crypto_prices (
  key        text primary key,
  eur        double precision not null check (eur > 0),
  source     text not null check (source in ('Coinbase', 'Bitstamp')),
  fetched_at timestamptz not null default now()
);

-- Deny-all like every application table above.
alter table public.crypto_prices enable row level security;

comment on table public.crypto_prices is
  'Server-only cache of daily crypto closing prices in euro, public market data. RLS deny-all is intentional; pg owner access bypasses RLS.';

-- ── Table privileges for the API roles ──────────────────────────────────────
-- The app never uses the Data API and connects as postgres, the owner of every
-- table, so anon / authenticated / service_role need no table privileges at
-- all. Supabase's default privileges for tables postgres creates still give
-- them TRUNCATE, REFERENCES, TRIGGER and MAINTAIN (TRUNCATE ignores RLS), so
-- revoke them here, last, after every table exists. The auth hook reads
-- profiles as supabase_auth_admin and needs SELECT. Re-runnable. For the live
-- database: db/migrations/20261130c_revoke_public_table_grants.sql.
revoke all on all tables in schema public from anon, authenticated, service_role;
alter default privileges for role postgres in schema public
  revoke all on tables from anon, authenticated, service_role;
grant select on public.profiles to supabase_auth_admin;
