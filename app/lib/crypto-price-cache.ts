/* The crypto_prices cache behind POST /api/crypto-prices, as a PriceCache
   (crypto-prices.ts). `query` is injected (app/lib/db.ts in the route, a fake
   in the tests), so this stays pure. A database fault costs a cache miss,
   never the answer: both halves swallow their errors, so the route also
   works before crypto_prices exists or while the database is down. */
import type { PriceCache, PriceMap } from "./crypto-prices.ts";

type Query = (text: string, params: unknown[]) => Promise<{ rows: { key: string; eur: number; source: string }[] }>;

export function sqlPriceCache(query: Query): PriceCache {
  return {
    async get(keys) {
      try {
        const { rows } = await query(`select key, eur, source from crypto_prices where key = any($1)`, [keys]);
        return Object.fromEntries(rows.map((r) => [r.key, { eur: r.eur, source: r.source }])) as PriceMap;
      } catch (err) {
        console.error("[crypto-prices] cache read failed:", err);
        return {};
      }
    },
    async put(prices) {
      const entries = Object.entries(prices);
      if (!entries.length) return;
      try {
        await query(
          `insert into crypto_prices (key, eur, source)
           select * from unnest($1::text[], $2::double precision[], $3::text[])
           on conflict (key) do nothing`,
          [entries.map(([k]) => k), entries.map(([, p]) => p.eur), entries.map(([, p]) => p.source)],
        );
      } catch (err) {
        console.error("[crypto-prices] cache write failed:", err);
      }
    },
  };
}
