/* The crypto_prices cache (crypto-price-cache.ts) against a fake `query`:
   no database, no network. The point is the failure path: a missing table or
   a database fault must cost only a cache miss, never the price.
   Run: npm test */
import { test } from "node:test";
import assert from "node:assert/strict";
import { sqlPriceCache } from "./crypto-price-cache.ts";
import { lookUpPrices } from "./crypto-prices.ts";
import { cpuMs } from "./cpu-time.ts";

type Call = { text: string; params: unknown[] };
function fakeDb(rows: { key: string; eur: number; source: string }[] = [], fail?: Error) {
  const calls: Call[] = [];
  const query = async (text: string, params: unknown[]) => {
    calls.push({ text, params });
    if (fail) throw fail;
    return { rows };
  };
  return { query, calls };
}
const missingTable = new Error('relation "crypto_prices" does not exist');
const quiet = <T>(fn: () => Promise<T>) => {
  const err = console.error;
  console.error = () => {};
  return fn().finally(() => (console.error = err));
};

test("Rows come back keyed, with eur and source", async () => {
  const db = fakeDb([{ key: "BTC:2026-03-19", eur: 61234.5, source: "Coinbase" }]);
  const got = await sqlPriceCache(db.query).get(["BTC:2026-03-19", "ETH:2026-03-19"]);
  assert.deepEqual(got, { "BTC:2026-03-19": { eur: 61234.5, source: "Coinbase" } });
});

test("Keys travel as a bound parameter, never inside the SQL", async () => {
  const db = fakeDb();
  const hostile = "BTC:2026-03-19'); drop table enquiries; --";
  await sqlPriceCache(db.query).get([hostile]);
  await sqlPriceCache(db.query).put({ [hostile]: { eur: 1, source: "Coinbase" } });
  for (const c of db.calls) assert.ok(!c.text.includes("drop table"), c.text);
  assert.deepEqual(db.calls[0].params, [[hostile]]);
  assert.deepEqual(db.calls[1].params, [[hostile], [1], ["Coinbase"]]);
});

test("Write: one statement, arrays in step, never overwrites", async () => {
  const db = fakeDb();
  await sqlPriceCache(db.query).put({
    "BTC:2026-03-19": { eur: 61234.5, source: "Coinbase" },
    "ZZB:2026-03-19": { eur: 2.25, source: "Bitstamp" },
  });
  assert.equal(db.calls.length, 1);
  assert.match(db.calls[0].text, /on conflict \(key\) do nothing/);
  assert.deepEqual(db.calls[0].params, [["BTC:2026-03-19", "ZZB:2026-03-19"], [61234.5, 2.25], ["Coinbase", "Bitstamp"]]);
});

test("Nothing to write: no query at all", async () => {
  const db = fakeDb();
  await sqlPriceCache(db.query).put({});
  assert.equal(db.calls.length, 0);
});

test("Missing table: a read is a miss and a write is dropped, neither throws", () =>
  quiet(async () => {
    const cache = sqlPriceCache(fakeDb([], missingTable).query);
    assert.deepEqual(await cache.get(["BTC:2026-03-19"]), {});
    await cache.put({ "BTC:2026-03-19": { eur: 1, source: "Coinbase" } });
  }));

test("Missing table: the price still comes from the exchange", () =>
  quiet(async () => {
    const exchange = async (url: string) => {
      assert.match(url, /^https:\/\/api\.exchange\.coinbase\.com\/products\/BTC-EUR\/candles/);
      return Response.json([[Date.parse("2026-03-19T00:00:00Z") / 1000, 1, 2, 3, 61234.5, 9]]);
    };
    const prices = await lookUpPrices([{ coin: "BTC", date: "2026-03-19" }], {
      fetch: exchange,
      cache: sqlPriceCache(fakeDb([], missingTable).query),
      today: "2026-12-02",
    });
    assert.deepEqual(prices, { "BTC:2026-03-19": { eur: 61234.5, source: "Coinbase" } });
  }));

test("Performance: reading 200 cached prices 1,000 times in under 250 ms CPU", async () => {
  const keys = Array.from({ length: 200 }, (_, i) => `BTC:${new Date(Date.UTC(2025, 0, 1 + i)).toISOString().slice(0, 10)}`);
  const cache = sqlPriceCache(fakeDb(keys.map((key) => ({ key, eur: 1, source: "Coinbase" }))).query);
  const start = cpuMs();
  for (let i = 0; i < 1000; i++) await cache.get(keys);
  assert.ok(cpuMs() - start < 250, `${(cpuMs() - start).toFixed(1)} ms`);
});
