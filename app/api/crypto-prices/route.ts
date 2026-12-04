/* Euro prices for the crypto calculator: POST { items: [{ coin, date }] }
   → { prices: { "BTC:2026-03-19": { eur, source } }, complete }.
   Only a ticker and a date arrive here, never amounts. The server asks
   Coinbase or Bitstamp (lib/crypto-prices.ts), so the visitor's address is
   not passed to them, and past days are cached in crypto_prices.
   Ported from aibn-irish-fintax, with Postgres in place of its MongoDB. */
import { NextResponse } from "next/server";
import { query } from "../../lib/db";
import { exchangeFetch, lookUpPrices, MAX_ITEMS } from "../../lib/crypto-prices";
import { sqlPriceCache } from "../../lib/crypto-price-cache";
import { allowPublicAction } from "../../lib/rate-limit";

const noStore = { "Cache-Control": "no-store" };

const pgCache = sqlPriceCache(query);

export async function POST(request: Request) {
  /* JSON only. A page on another site cannot send this content type without a
     preflight, which gets no permission here, so other sites cannot make
     their visitors' browsers spend our look-ups. */
  if (!(request.headers.get("content-type") ?? "").toLowerCase().startsWith("application/json")) {
    return NextResponse.json({ error: "unsupported_media_type" }, { status: 415, headers: noStore });
  }

  /* This limiter is what stands between the public and the exchanges, so if
     its counters cannot be read the request is refused, not let through
     uncounted: the page then asks for the price to be typed. */
  const allowed = await allowPublicAction({
    action: "crypto-prices",
    identity: "site",
    ip: { max: 120, windowSeconds: 600 },
    identityLimit: { max: 3000, windowSeconds: 600 },
    failClosed: true,
  });
  if (!allowed) return NextResponse.json({ error: "rate_limited" }, { status: 429, headers: noStore });

  // 200 items are about 8KB. The length header can be absent, so the text
  // itself is measured before it is parsed.
  let items: unknown;
  try {
    const text = await request.text();
    if (text.length > 32_000) return NextResponse.json({ error: "too_large" }, { status: 413, headers: noStore });
    items = (JSON.parse(text) as { items?: unknown }).items;
  } catch {
    return NextResponse.json({ error: "bad_request" }, { status: 400, headers: noStore });
  }
  if (!Array.isArray(items) || items.length > MAX_ITEMS || !items.every((i) => i && typeof i === "object")) {
    return NextResponse.json({ error: "bad_request" }, { status: 400, headers: noStore });
  }

  // `complete: false`: some look-ups were left for the next request, so a
  // missing key does not mean "no price".
  let complete = true;
  const prices = await lookUpPrices(items as { coin: string; date: string }[], {
    fetch: exchangeFetch,
    cache: pgCache,
    onIncomplete: () => (complete = false),
  });
  return NextResponse.json({ prices, complete }, { headers: noStore });
}
