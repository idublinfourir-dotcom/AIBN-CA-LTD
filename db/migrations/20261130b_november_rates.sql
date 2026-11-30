begin;

-- Part 2 of 2 for the November 2026 rates (part 1, the min_loan column:
-- 20261130a_mortgage_min_loan.sql, which must already be applied).
--
-- Brings the live rates up to the figures verified in the aibn-irish-fintax
-- project (rate audit of 16 November 2026, mortgage terms of 17 November 2026).
--
-- 1. Mortgage products: the 18 rows seeded in July 2026 are switched off, not
--    deleted, so they stay as the backup (re-activate them and delete the new
--    rows to undo). The 56 November rows come straight from LENDER_PRODUCTS in
--    app/lib/ireland-mortgage.ts (generated, not typed by hand). High Value
--    rates carry a minimum loan (min_loan), which the calculator checks.
-- 2. mortgage_settings.rates_as_of: 'July 2026' to 'November 2026'.
-- 3. tax_rates: PRSI is now a blended rate for the year, nine months at the
--    old rate and three at the new (the rate rises each 1 October). Before:
--    2025 0.041, 2026 0.042. After: 2025 0.04125, 2026 0.042375, the values in
--    RATES_2025 / RATES_2026. Every other stored field already matches the code.
-- 4. One rate_audit row per change, as a record of what changed and when (the
--    mortgage and income tax editors do not write rate_audit themselves).
--
-- Apply AFTER the code that reads min_loan is live. The old code ignores
-- min_loan, so run early it would show the High Value rates to every borrower.
-- NOT re-runnable: the guard below stops a second run (it would switch these
-- rows off and add them again). The guard also fails if part 1 is missing.
--
-- Apply with: node scripts/db-migrate.mjs db/migrations/20261130b_november_rates.sql

do $$
begin
  if exists (select 1 from mortgage_products where min_loan is not null) then
    raise exception 'November 2026 rates already applied (High Value rows exist)';
  end if;
end $$;

update mortgage_products set active = false, updated_at = now() where active;

insert into mortgage_products
  (lender, name, rate_type, rate_percent, aprc_percent, max_ltv, green, cashback,
   revert_rate_percent, cashback_percent, cashback_flat, min_loan, details, audience)
-- Casts: a VALUES column that is null on every row is typed text otherwise.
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
) as v(lender, name, rate_type, rate_percent, aprc_percent, max_ltv, green, cashback,
       revert_rate_percent, cashback_percent, cashback_flat, min_loan, details, audience);

update mortgage_settings set rates_as_of = 'November 2026', updated_at = now() where id = 1;

update tax_rates set rates = jsonb_set(rates, '{prsi,rate}', '0.04125'),  updated_at = now() where year = 2025;
update tax_rates set rates = jsonb_set(rates, '{prsi,rate}', '0.042375'), updated_at = now() where year = 2026;

insert into rate_audit (area, action, summary, details, changed_by) values
  ('mortgage-products', 'update', 'November 2026 snapshot: 18 July rows switched off, 56 rows added, rates as of November 2026',
   '{"source": "db/migrations/20261130b_november_rates.sql"}'::jsonb, 'migration'),
  ('tax-rates', 'update', 'PRSI blended rate: 2025 4.1% to 4.125%, 2026 4.2% to 4.2375%',
   '{"source": "db/migrations/20261130b_november_rates.sql"}'::jsonb, 'migration');

commit;
