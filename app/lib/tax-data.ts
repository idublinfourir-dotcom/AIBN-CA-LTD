/* Server-side loader for the Ireland income tax calculator.
   Reads the per-year rate config from Postgres (tax_rates, one JSONB row per
   tax year, editable in /admin/tax-rates); falls back to the versioned
   RATES_<year> configs in ireland-income-tax.ts when the DB is unreachable,
   the row is missing, or the stored JSON fails validation, so the calculator
   never renders with broken numbers.

   JSON has no Infinity: the open-ended upper bound of the last USC band and
   the last pension age band are stored as null and converted back on read. */

import { query } from "./db";
import type { YearRates } from "./ireland-income-tax";
import { FALLBACK, TAX_YEARS, parseYearRates } from "./tax-rates-parse";

export { TAX_YEARS, parseYearRates, yearRatesToJson } from "./tax-rates-parse";

/* ---------- loader ---------- */

export async function getTaxRates(): Promise<Record<number, YearRates>> {
  try {
    const { rows } = await query<{ year: number; rates: unknown }>(
      `select year, rates from tax_rates where year = any($1)`,
      [[...TAX_YEARS]],
    );
    const out: Record<number, YearRates> = { ...FALLBACK };
    for (const row of rows) {
      const parsed = parseYearRates(row.year, row.rates);
      if (parsed) out[row.year] = parsed;
      else console.error(`[tax] stored rates for ${row.year} failed validation; using fallback`);
    }
    return out;
  } catch (err) {
    console.error("[tax] DB read failed, using static rate configs:", err);
    return { ...FALLBACK };
  }
}
