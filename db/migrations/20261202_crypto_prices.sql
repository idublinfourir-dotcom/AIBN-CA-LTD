begin;

-- The price cache behind the crypto tax calculator
-- (app/api/crypto-prices/route.ts): closing euro prices fetched from Coinbase
-- or Bitstamp, one row per coin and past day, key "BTC:2026-03-19". A past
-- close never changes, so rows are never updated or expired. Public market
-- data only: no visitor, amount or address is stored.
--
-- Additive and safe to apply before or after the code ships: the route treats
-- a missing table as a cache miss. Without it every look-up goes to the
-- exchanges, and a long list of trades may take several rounds to price.
--
-- Apply with: node scripts/db-migrate.mjs db/migrations/20261202_crypto_prices.sql

create table if not exists crypto_prices (
  key        text primary key,
  eur        double precision not null check (eur > 0),
  source     text not null check (source in ('Coinbase', 'Bitstamp')),
  fetched_at timestamptz not null default now()
);

-- Same public API boundary as every application table (see db/schema.sql).
-- The default privileges were revoked on 30 Nov 2026, so the revoke is only
-- a guard.
alter table public.crypto_prices enable row level security;
revoke all on public.crypto_prices from anon, authenticated, service_role;

comment on table public.crypto_prices is
  'Server-only cache of daily crypto closing prices in euro, public market data. RLS deny-all is intentional; pg owner access bypasses RLS.';

commit;
