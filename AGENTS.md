## AIBN Chartered Accountants Ltd — Agent Instructions

Persistent rules for repo. Apply **every Agent session** automatically.
Git push/merge workflow: see `CLAUDE.md`.


## Project

Marketing site for **AIBN Chartered Accountants Ltd**, a partner-led chartered accountancy practice in Ireland (audit, tax, bookkeeping, payroll, advisory); the tax tools are Irish. British/Irish spelling; tone: professional, plain English, no jargon.



## Stack

- **Next.js 16** (App Router)
- **React 19**, **TypeScript**
- **Tailwind CSS v4** (`app/globals.css` with `@theme` tokens)
- **Framer Motion** (`motion` package, import from `motion/react`) — scroll reveals, count-up, accordion
- **Supabase** — Postgres (via `pg`) + **Supabase Auth** (`@supabase/ssr`, cookie sessions, RLS)
- **Fonts:** Fraunces (display), Geist (body) — loaded in `app/layout.tsx`

Commands: `npm run dev` · `npm run build` · `npm run lint`

---

## Structure

```
app/
  page.tsx, about/, contact/, services/   # marketing routes
  _pricing/          # hidden route — see "Hidden for now" below
  login/, signup/, portal/, admin/, auth/{confirm,callback}/  # auth routes
  components/      # UI, layout, sections + motion primitives
  lib/content.ts   # site config, services, pricing, copy data
  lib/images.ts    # curated Unsplash URLs (used as CSS background-image)
  lib/db.ts        # Postgres pool (pg) — contact write, admin reads
  lib/supabase/    # @supabase/ssr browser/server/admin clients, guards, session helper
  globals.css      # brand tokens, easing/animation tokens, base styles
proxy.ts           # (Next 16 middleware) refreshes session + gates /portal, /admin
```

- **Motion primitives** (client components, all reduced-motion safe):
  `reveal.tsx` (scroll fade-up), `count-up.tsx` (stats), `clip-reveal.tsx`
  (image clip), `accordion.tsx` (FAQ), `back-to-top.tsx`.

- **Pages** compose section components; keep pages thin.
- **Copy + structured data** live in `app/lib/content.ts` — edit there, don't hardcode in components.
- **Reusable UI** (`Button`, `Card`, etc.) → `app/components/ui.tsx`.
- **Page sections** (Hero, Faq, etc.) → `app/components/sections.tsx`.
- **Server actions** → colocate with route (e.g. `app/contact/actions.ts`).


## Hidden for now (since 2026-08-20)

Pricing is hidden site-wide until the fee model is decided. Nothing was
deleted — every item is a comment-out or a reversible rename, so unhiding
means undoing exactly this list. Don't re-add pricing links or fee claims
elsewhere while this stands.

| What | Where | How it was hidden |
| --- | --- | --- |
| `/pricing` route | `app/pricing/` → `app/_pricing/` | Underscore-prefixed folders are private in the App Router, so the route no longer resolves. The page, `PricingTable` and `pricingTiers`/`pricingAddons` in `app/lib/content.ts` are untouched. |
| Header nav link | `app/components/site-header.tsx` (`secondaryLinks`) | Entry removed; restore `{ href: "/pricing", label: "Pricing" }`. Covers desktop nav and mobile menu — both render the same array. |
| Footer link | `app/components/site-footer.tsx` (`firmLinks`) | Entry removed; restore `{ label: "Pricing", href: "/pricing" }`. |
| Sitemap URL | `app/sitemap.ts` | `"/pricing"` removed from `staticPages`. |
| Portal quick-link card | `app/portal/page.tsx` | "Plans & pricing" card removed. |
| Pricing FAQ | `app/components/sections.tsx` (`faqs`) | "How does your pricing work?" commented out in place. |
| Process step wording | `app/components/sections.tsx` (`steps`) | "Fixed-fee proposal" / "Clear scope, fixed monthly fee. No surprises." → "Written proposal" / "Clear scope, agreed upfront. No surprises."; original in a comment. |
| Contact next-steps bullet | `app/contact/page.tsx` (`nextSteps`) | "A fixed-fee proposal in writing" reworded to drop the fee claim; original in a comment. |

Whenever anything else gets hidden rather than deleted, add a row here.


## Conventions

- Functional React components; default exports for pages/layouts.
- Tailwind utility classes only — use brand tokens (`canvas`, `surface`, `ink`, `ink-body`, `muted`, `primary-*`, `secondary-*`, `navy-*`), not arbitrary hex in components.
- Form fields can stay `text-sm`: `globals.css` lifts input/select/textarea text
  to 16px on touch devices (`pointer: coarse`), because iOS zooms the page on
  focusing anything smaller. Don't override it with `!important`.
- Display headings: `font-display`; body: default `font-sans`.
- Preserve accessibility: skip link, semantic HTML, focus states.
- SEO: use `metadata` exports on pages; site URL + defaults in `app/layout.tsx`.
  The canonical comes from the root layout (`alternates: { canonical: "./" }`,
  resolved per page against `metadataBase`), so don't set
  `alternates.canonical` on a page unless it truly has a different canonical.
  A page that sets its own `alternates` replaces the inherited one: keep the
  `canonical: "./"` in it.
- Minimize scope — match existing patterns; no refactor of unrelated files.
- No new dependencies unless task clearly needs them.

### Motion & imagery

- Animate with **Framer Motion** (`motion/react`) — never hand-rolled
  IntersectionObserver. Reuse primitives in `app/components/` before adding new.
- Animate `transform` / `opacity` only; custom ease-out is `ease-snappy`
  token (`cubic-bezier(0.23,1,0.32,1)`); UI ≤300ms, reveals ~600–900ms.
- Every motion respects `prefers-reduced-motion` (drop movement, keep content).
  `Reveal`/`ClipReveal` server-render their **hidden** start state, because the
  server can't know the visitor's setting; reduced motion then shows content via
  an instant `animate` on mount, and a `<noscript>` style in `app/layout.tsx`
  (keyed on `data-reveal`) shows it without JS. Keep `initial` identical on
  server and client: setting `initial={false}` for reduced motion left the
  server's `opacity: 0` in place and blanked whole sections for those visitors.
- An element's own `clip-path` hides it from IntersectionObserver in Chromium
  (ratio 0), so `whileInView` on a fully clipped element never fires. Observe an
  unclipped wrapper and animate the inside, as `ClipReveal` does.
- **`transform` on ancestor breaks `position: sticky` on descendants** — never
  wrap sticky-aside grid in `Reveal` (or any transformed element).
- Header is **`sticky top-0` on `<header>` element itself** (not inner
  div — inner sticky child fills short parent, can't stick).
- Photos = CSS `background-image` from `lib/images.ts` over gradient scrim
  (no `next/image` remote config); verify any new Unsplash URL returns 200.
  `PageHero` renders a `<link rel="preload" as="image">` for its photo, which
  React hoists into `<head>`: that photo is usually the page's largest paint.
  `ReactDOM.preload()` from a server component only reached the RSC payload,
  not the HTML, on Next 16.4, so keep the `<link>`.
- Homepage hero clips (`public/hero-*.mp4` / `.jpg`) have a size budget in
  `app/lib/hero-media-budget.test.ts`, which also holds the ffmpeg command
  for re-encoding a new clip (720p H.264, faststart, no audio).

### Auth & data

- **Auth = Supabase Auth via `@supabase/ssr`.** Browser client `lib/supabase/client.ts`,
  server client `lib/supabase/server.ts`, session refresh + route gating in `proxy.ts`
  (matcher = `/portal` + `/admin` only), guards in `lib/supabase/guards.ts`
  (`requireUser`, `requireAdmin`, `requireClient`, `getSessionUser`).
- **Roles** live in `public.profiles.role` (`client` | `admin`). The `handle_new_user`
  signup trigger is **single source of truth**: sets `role='admin'` only when
  email matches one hardcoded admin address (`fineanswer2025@gmail.com`,
  case-insensitive), else `client`. Holds for every sign-in path (password
  or Google OAuth); intentionally **no profile UPDATE policy**, so a
  client can't self-promote. Change admin by editing that email in the trigger
  (via migration/MCP).
- **Signup requires verified email ownership.** `app/signup/actions.ts` creates
  the account with `auth.admin.generateLink({ type: "signup" })` and mails the
  confirmation link itself over the firm's SMTP, then returns the form's "Check
  your email" state. It fails closed (deletes the new user) both when the
  account comes back already confirmed, which means the dashboard's "Confirm
  email" setting is off, and when the send is refused. `/auth/confirm` verifies
  the OTP, establishes the session and claims matching guest enquiries. Never
  restore Admin API `email_confirm: true` signup, and never revert this to
  `auth.signUp()`: the full reasoning is under "Signup confirmation (sent by
  this app, not by Supabase)" below.
- **Never render a provider error verbatim on a form.** Log `message`/`status`/
  `code`, show copy of our own. Supabase's wording is not written for the person
  at the keyboard, it can leak internals, and an unparseable body reaches the
  screen as the literal string `{}` (seen in production on signup). Map on
  `code`, which is a documented part of the API, never on message text. Login
  uses `app/lib/login-errors.ts` (pure, unit-tested); signup does it inline.
  Two rules when adding a case: wrong password, unknown address and malformed
  address all return `invalid_credentials`, so they must keep ONE shared message
  or the form becomes an enumeration oracle Supabase had closed; and
  `email_not_confirmed` must keep its own actionable message, or anyone who
  signed up without clicking the link is stranded with correct details and no
  way to find out why.
- **Google OAuth** via `signInWithOAuth` → `/auth/callback` exchanges PKCE
  code. OAuth users get `client` profile from same trigger. Provider
  enabled in Supabase dashboard (not via code/MCP). `redirectTo` =
  `window.location.origin/auth/callback` (adapts per host). Google's authorized
  redirect URI is the **Supabase** callback (`https://<ref>.supabase.co/auth/v1/callback`),
  not app URL. Supabase **Auth → URL Configuration** must allow-list both
  the live domain's callback (`https://www.aibncharteredaccountants.ie/auth/callback`)
  and local (`http://localhost:3000/**`: note **http**). Production is the
  Vercel project `aibn-ca-ltd` on that domain; `ca-farm.vercel.app` no longer
  exists, and `aibn-ca-ltd.vercel.app` 308-redirects to `www` (a `has: host`
  rule in `next.config.ts`; Next anchors the host value, so preview URLs are
  not redirected). Functions run in `dub1` (`vercel.json`), next to Supabase. Consent screen is External: add test users or Publish.
- **Every `next` redirect parameter goes through `safeNextPath`**
  (`app/lib/safe-redirect.ts`, unit-tested): the login action, `/auth/callback`
  and `/auth/confirm`. Never hand-roll a "starts with `/` but not `//`" check:
  browsers resolve `/\evil.example` and `/<tab>/evil.example` to an external
  host, and that check passed both, which made `/login?next=` an open redirect
  until 2026-10-17. The helper parses the value as a browser would and keeps it
  only when it stays on this site.
- **Role in JWT:** `custom_access_token_hook` (DB function) stamps a `user_role`
  claim from `profiles`; enable "Customize Access Token (JWT) Claims" hook in
  dashboard to activate. `getSessionUser` prefers that claim, falls back to
  `profiles` lookup when absent — so header needs no per-request DB query once
  hook on.
- **Role lookups for redirect/gating use `pg`** (login action, `/auth/callback`,
  `requireAdmin`) — reading `profiles.role` via Supabase client right after
  sign-in is unreliable (RLS + session timing), so query `pg` pool by user id.
- **Enquiry ownership uses `enquiries.user_id` exclusively in the portal.**
  Matching guest enquiries by email is allowed only in
  `claimVerifiedGuestEnquiries`, called immediately after a successful email
  confirmation or Google OAuth exchange. Never add an email fallback to portal
  reads/actions: an unproved address is not an ownership boundary.
- **Header auth read SERVER-SIDE**: root layout calls `getSessionUser()`
  (local `getClaims`, no network) and passes `user` (email/name/avatar/role) to
  `<SiteHeader>`; logout is the **server action** in `app/auth/actions.ts` (clears
  cookie server-side). Do **not** read session in browser for header
  — SSR cookie not reliably readable client-side. `/admin` and `/portal` render
  own shells (sidebar + topbar); `ChromeGate` hides public header/footer there.
  Below `md` the sidebar is hidden and `DashMobileNav` (in `dashboard-nav.tsx`)
  opens the same sidebar content as a drawer from the topbar, so phones keep
  full navigation.
- **Two data paths by design:** `lib/db.ts` (`pg`) for contact write, admin
  enquiries read, all role lookups; `supabase-js` for auth/session.
- **RLS deny-all is intentional on 14 tables**: `enquiries`,
  `enquiry_messages`, `rate_audit`, `calculator_settings`, `cgt_settings`,
  `cgt_multipliers`, `mortgage_settings`, `mortgage_products`, `tax_rates`,
  `request_rate_limits`, `toolkit_resources`, `toolkit_requests`,
  `mail_failures`, `crypto_prices` all keep
  **RLS enabled with no policy**: the public Supabase API (anon/`authenticated`)
  is denied; the server reaches them via the `pg` owner connection, which
  **bypasses RLS**. The security advisor's
  `rls_enabled_no_policy` INFO on these is **expected, not a bug** — leave it.
  **Never add a permissive policy** (e.g. `using (true)`) to silence it: on
  `enquiries` that leaks customer PII, on the rate/settings tables it lets the
  public API tamper with tax rates. Each table carries a `comment on table`
  spelling this out. Only add a policy if a specific read moves to client-side
  `supabase-js`, and then scope it read-only to that need.
- **Table grants and the Data API (Supabase change, 30 Oct 2026).** From that
  date Supabase stops auto-granting `anon` / `authenticated` / `service_role`
  on new `public` tables, and its notice says to add `grant` statements to
  every migration. **Do not follow that advice here.** The app never uses the
  Data API (no `supabase.from()` or `.rpc()` anywhere; supabase-js is for auth
  only), and the `pg` connection logs in as `postgres`, the owner of every
  table, which needs no grant. Granting those roles would leave enquiries and
  the rate tables one RLS policy away from the public API. Checked read-only
  on 2026-10-17: none of the three roles had select/insert/update/delete on
  any `public` table. A recheck on 2026-11-30 found they still held TRUNCATE,
  REFERENCES, TRIGGER and MAINTAIN on all 14 tables (TRUNCATE ignores RLS),
  from the default privileges for tables `postgres` creates. `db/schema.sql`
  now ends by revoking all table privileges from the three roles and from
  those defaults, and production has the same revoke
  (`db/migrations/20261130c_revoke_public_table_grants.sql`, applied 30 Nov
  2026; afterwards none of the three roles held any privilege on any `public`
  table). A new table needs only RLS enabled and its `comment on table`, as
  above.
  - **Codified 2026-11-30:** `db/schema.sql` now carries the revokes and
    `grant select on public.profiles to supabase_auth_admin`, which
    `custom_access_token_hook` needs (without it the hook swallows the error
    and stamps every user `client`). Before that, an environment built from
    `schema.sql` differed from production.
- **Secrets** live in `.env.local` locally — `DATABASE_URL`, `NEXT_PUBLIC_SUPABASE_URL`,
  `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, **`SUPABASE_SERVICE_ROLE_KEY`** (server-only,
  never `NEXT_PUBLIC`), and the `SMTP_*` / `MAIL_*` keys. Same keys set in **Vercel**
  project env for Production. The `SMTP_*` and `MAIL_FROM` keys were missing
  there until 2026-11-03, so the live site sent no email at all before then.
  Preview has none on purpose, so preview builds never send mail. Never echo or
  commit them. Run Supabase security advisors after any DDL.
- **Security headers** set in `next.config.ts` (`headers()`, all routes): CSP, HSTS
  (prod), X-Frame-Options DENY, nosniff, Referrer-Policy, Permissions-Policy. CSP allows
  `'unsafe-inline'` (no nonce yet) and dev-only `'unsafe-eval'` + localhost ws; it
  allow-lists Supabase (`connect-src`) and Google avatar / Unsplash image hosts.
- **Vercel Web Analytics** (`<Analytics />` from `@vercel/analytics/next` in
  `app/layout.tsx`) sits inside the footer's `ChromeGate` on purpose: it unmounts
  on `/admin` and `/portal`, so signed-in activity is never sent to Vercel. It
  sends the pathname without the query string and loads from this origin, so the
  CSP needed no new host (only `next dev` allows `va.vercel-scripts.com`, for the
  package's debug script). It also has to be switched on in the Vercel dashboard
  (Project, Analytics, Enable). `e2e/site.spec.ts` checks the tracked and
  untracked areas.

### Editable calculator rates (CGT, VAT, Corp Tax, R&D, Capital Allowances, CAT)

- Six calculators (`ireland-cgt`, `ireland-vat`, `ireland-corporation-tax`,
  `ireland-rd-tax-credit`, `ireland-capital-allowances`, `ireland-cat`) share one
  **DB-first-with-code-fallback** pattern so an admin updates rates after a
  Budget with no redeploy:
  - Each calculator's maths + rates live in a pure `app/lib/ireland-<x>.ts`
    (`*_CONFIG_DEFAULT` is the code fallback, `parse<X>Config` validates a
    stored blob) — no React/IO, unit-tested.
  - `app/lib/<x>-data.ts` wraps the shared `getCalculatorConfig` (from
    `app/lib/calculator-settings.ts`) to read one JSONB row per calculator from
    `calculator_settings` (key = calculator slug); falls back to the code
    default on a missing row, invalid value, or DB error — never throws, never
    renders broken numbers.
  - `app/admin/<x>-rates/{page,actions,‑manager}.tsx` is a **two-phase**
    preview→confirm editor: phase 1 validates (`app/lib/<x>-guardrails.ts`) and
    returns a diff (`app/lib/rate-diff.ts`); phase 2 re-parses the previewed
    payload and writes via `saveCalculatorConfig`, then logs to `rate_audit`
    (`app/lib/rate-audit.ts`, area `<x>-settings`). `requireAdmin` re-checked on
    both phases.
  - `app/lib/editable-calculators.ts` registers each calculator (label, admin
    href, reviewed-at loader) so the admin dashboard's review-reminder + nav
    badge cover all six.
  - CGT is the one exception with extra state: it also keeps a
    `cgt_multipliers` table (indexation multipliers) alongside `cgt_settings`.
  - Adding a **new** editable calculator = clone this file set (cheapest
    reference: `ireland-cat.ts` + `cat-data.ts` + `admin/cat-rates/*`, added
    2026-07) — do not invent a new storage shape.
- **Rates come from the sibling project `aibn-irish-fintax`.** Its pure
  engines (`app/lib/ireland-*.ts`, `tax-rates-parse.ts`, `cpu-time.ts`) and
  their tests were copied whole on 30 Nov 2026 and differ only in comments
  ("Supabase" for "MongoDB"). To resync: diff each file against
  `git -C ../aibn-irish-fintax show HEAD:app/lib/<file>`, copy, then fix the
  components `tsc` flags, taking English copy from fintax's
  `app/lib/messages/*.ts` (this site has no translations). Then check the live
  rows that override code: `tax_rates`, `mortgage_products`,
  `mortgage_settings`. Deliberate differences: the R&D calculator opens on the
  current-law period, not the Finance Bill one.
- **Mortgage `min_loan`**: High Value rates carry a minimum loan (€250,000, or
  €300,000 for Avant) and are hidden below it. Editable in
  `/admin/mortgage-rates`; `db/schema.sql` seeds the November 2026 snapshot,
  generated from `LENDER_PRODUCTS`.

### Rental, crypto and stamp duty calculators (from aibn-irish-fintax, 2 Dec 2026)

- `/tools/ireland-rental-tax`, `/tools/ireland-crypto-tax` and
  `/tools/ireland-stamp-duty`, in `CALCULATOR_TOOLS` (tabs and header menu)
  and the sitemap. Stamp duty sits with the tax calculators, where fintax
  moved it from its Personal Hub on 27 Nov 2026; it was never under
  `/personal` here, so there is no redirect.
- Engines are byte-copies of fintax `HEAD` with their tests:
  `ireland-rental-tax.ts` (on the income tax engine and `tax_rates`),
  `ireland-crypto-cgt.ts` (rate and exemption from `getCgtData`),
  `ireland-stamp-duty.ts` (statute, no database), `crypto-prices.ts`,
  `crypto-paste.ts`. The forms are fintax's with `useT` removed; their English
  copy is in `app/lib/messages/{rental,crypto,stamp-duty}.ts` (fintax's `en`
  block only, same keys) and `useFormat()` in `calculator-fields.tsx` gives
  the en-IE formatters under fintax's names. Not ported: translations, the
  Budget link, the Chartered Accountant note, guide links, home cards.
- Crypto prices: `POST /api/crypto-prices` takes `{ items: [{ coin, date }] }`
  and asks Coinbase Exchange, then Bitstamp (public, keyless). Past days are
  cached for good in `crypto_prices` (`db/migrations/20261202_crypto_prices.sql`,
  applied 2 Dec 2026) through `app/lib/crypto-price-cache.ts`; a missing table
  or database fault is a miss, never an error (unit-tested with a fake query). Rate limited
  120 per IP and 3,000 site-wide per 10 minutes with `failClosed`, since the
  limiter is all that stands between the public and the exchanges. Only a
  ticker and a date reach the server, never amounts.
- **Every calculator sits in `CalculatorFrame`** (`calculator-fields.tsx`), a
  fieldset disabled until React hydrates. Without it a value typed before
  hydration stayed on screen but never reached state: the result ignored it
  and the next edit wrote the old value back. A new calculator page uses it
  too; `e2e/calculator-frame.spec.ts` lists the pages it checks.
- **Differs from fintax on purpose (2 Dec 2026), keep on a resync:**
  `crypto-prices.ts` ignores a Bitstamp day with no trades. Bitstamp still
  sends a candle for it, repeating the last trade's price: ZEC/EUR showed
  €206.38 from 19 March to October 2026 while Kraken traded it near €1,185,
  and 53 of 82 Bitstamp-only coins had a no-trade day in the month checked.
  Such a day now has no price and the page asks for one. Also three speed
  budgets in the crypto tests were raised (paste 600ms, cached prices 600ms,
  1,000 rows 1,000ms): fintax's limits failed whenever the full suite ran at
  once on this 12-core machine. Checked against the real APIs the same day:
  25 Coinbase prices (BTC, ETH, SOL, XRP, LTC on five dates) were identical to
  fintax's code and within 0.07% of Kraken's daily close.
- Tests never call the exchanges: unit tests inject a fake `fetch`; the e2e
  server runs with `CRYPTO_PRICE_TEST_ORIGIN=http://127.0.0.1:3199`, the fake
  in `e2e/fake-exchange.ts`, which prices only made-up `ZZ` tickers (the specs
  delete their `ZZ%` rows). Leave that variable unset everywhere else.

### Signup confirmation (sent by this app, not by Supabase)

- **Supabase does not mail the confirmation link.** `app/signup/actions.ts`
  calls `auth.admin.generateLink({ type: "signup" })`, which creates the
  account unconfirmed and returns the token hash **without sending anything**,
  then mails it over the firm's own SMTP with the template in
  `app/lib/signup-email.ts`. Do not revert this to `auth.signUp()`.
- Why: `signUp()` puts the message in a dashboard template and makes delivery
  depend on the project's custom SMTP panel. A bad setting there answers
  `500 unexpected_failure / "Error sending confirmation email"` and GoTrue
  rolls the user back, so signup breaks completely and the cause is invisible
  outside the dashboard logs. That happened in production on 15 Sep 2026. The
  mailbox that sends enquiry and reply mail was working throughout.
- The URL is built here as `/auth/confirm?token_hash=…&type=email`, **not**
  from `properties.action_link`. The action_link routes through Supabase's own
  `/verify` endpoint and returns a PKCE `code`, which `/auth/confirm` does not
  read and which cannot be exchanged on a different device from the one that
  signed up. `type=email` is what that route hands to `verifyOtp`.
- This send is the one mail failure in the codebase that is **not**
  best-effort: the link is the second half of the transaction, so a refused
  send deletes the account and says so, rather than leaving one that can never
  be confirmed.
- Consequences worth knowing: the Supabase **email template and custom SMTP
  panel no longer affect signup at all**, and an already-registered address now
  surfaces as a `generateLink` error instead of `signUp`'s obfuscated
  empty-identities success.

### Forgot password (a typed code, not a clicked link)

- `/forgot-password` is the whole flow, in two server actions in
  `app/forgot-password/actions.ts`. Step 1 `requestResetCode` calls
  `auth.admin.generateLink({ type: "recovery" })`, which mints the token and
  returns `email_otp` **without Supabase sending anything**, then mails it over
  the firm's SMTP with `app/lib/reset-email.ts`. Step 2
  `resetPasswordWithCode` calls `verifyOtp({ email, token, type: "recovery" })`
  on the **SSR** client (so the session cookie gets written), then
  `updateUser({ password })`. Same MINT-here-MAIL-ourselves split as signup.
- **The code's length is not fixed and must never be hardcoded.** Supabase's
  Email OTP Length is a dashboard setting this repo cannot read. Measured
  against the live project on 2026-09-21 it returns **eight** digits, not the
  six that most documentation shows. `CODE_SHAPE` accepts `\d{6,10}` and lets
  Supabase judge correctness; no UI copy, email copy or test states a digit
  count, and `reset-email.test.ts` pins that. A hardcoded 6 was written first
  and only caught by probing the real project: do not reintroduce one.
- **No link in the mail, on purpose.** A typed code works on a different device
  from the one that asked, which the signup `action_link` cannot do, and it
  keeps `/auth/confirm` narrowed to `type=email` so this feature widens no
  existing verification route. `ALLOWED_OTP_TYPES` there stays `["email"]`.
- **Step 1 answers identically for every address**, registered or not.
  `generateLink` returns `404 User with this email not found` for an unknown
  one; that is swallowed and the same "a code is on its way" screen renders. A
  reset form that answers differently is an account-enumeration oracle, and
  here the fact leaked would be "this person banks with these accountants".
  Note the protection is partial while signup still reports "An account with
  this email already exists": that is a reason to fix signup, not to leak twice.
- **The send is best-effort here, unlike signup.** There is no half-made account
  to roll back, and "we couldn't send it" would itself confirm the address
  exists. A refused send is logged loudly and the same screen renders.
- Step 2 is the **brute-force boundary**: throttled per email and per IP under
  its own `password-reset-verify` key, separate from step 1's
  `password-reset-request`. The password is validated (shared
  `validatePassword`) **before** `verifyOtp` runs, because the code is
  single-use and a weak-password rejection afterwards would strand the user.
  Wrong, expired and already-used codes all return one message.
- A successful reset calls `signOut({ scope: "others" })`: a reset exists
  because the old password may be in someone else's hands, so every other
  session for that account goes. Best-effort, logged on failure.
- **Reset does not claim guest enquiries.** It does prove email ownership, but
  that boundary stays where `claimVerifiedGuestEnquiries` puts it (signup
  confirm and the OAuth callback). Do not widen an ownership boundary as a side
  effect of a password feature.
- Not gated for Google-only accounts: someone who signed up with Google can set
  a password and end up with two sign-in methods. Deliberate, and cheap to gate
  in step 1 if that is not wanted.
- Verified 2026-09-21 against the live project with a throwaway account (since
  deleted): code verifies, is single-use, replaces the password, the old
  password stops working, a wrong code is refused, and an unknown address 404s.
  `smtp.zoho.com:465` accepted credentials on the same date via a connect-only
  check.

### Outbound email (SMTP)

- **EmailJS is gone.** Every email the site sends goes over plain SMTP through
  `app/lib/mailer.ts` (nodemailer). `sendMail` is best-effort: it returns `false`
  and logs on a missing config or a refused send, and never throws, so a mail
  problem can never take down the database write that preceded it. It is
  server-only. The `EmailJs_*` env vars are dead and can be deleted.
- Config is `SMTP_HOST` / `SMTP_PORT` / `SMTP_USER` / `SMTP_PASS`, plus optional
  `MAIL_FROM` and `MAIL_REPLY_TO` (both default to `SMTP_USER`) and
  `FIRM_NOTIFY_TO` (where firm alerts go; defaults to the Reply-To mailbox). With none set,
  sending is a logged no-op and the app still works. Verified end to end
  2026-09-10 against Zoho: **`smtp.zoho.com:465`**, sending as
  `info@aibncharteredaccountants.ie`, authenticating with a 12-character Zoho
  app password. **`smtppro.zoho.com` returns `554 5.7.8 Access Restricted` for
  this account** on 465 and 587 despite being what Zoho's docs recommend for
  custom domains: do not "fix" the host to smtppro.
- **A failed send is never silent** (added 2026-11-03). That "logged no-op" is
  how the live site sent nothing from launch to 2026-11-03 without anyone
  noticing: enquiries saved, `/admin` looked healthy, and Vercel's Hobby plan
  keeps logs for an hour. Now `sendMail` and `notifyFirm` also write a row to
  `mail_failures` (`app/lib/mail-failures.ts`) for every skipped or refused
  send, and the admin layout shows a red strip under the topbar on every
  `/admin` page (`app/admin/mail-health-notice.tsx`):
  - **"Email is switched off"** when `SMTP_HOST` / `SMTP_USER` / `SMTP_PASS` is
    missing on this deployment. Read from the environment on each render, so
    it cannot be dismissed; it clears when the settings are added.
  - **"N emails could not be sent"** for open rows, listed newest first with
    what each was and an Open link to the enquiry, until the admin presses
    Dismiss (`app/admin/mail-actions.ts`).
  - Every `sendMail` call names its `kind` (the type makes it required) and,
    where there is one, the `adminHref` to follow up on. A new kind of email
    gets a label in `MAIL_KIND_LABELS` (`app/lib/mail-health.ts`).
  - Rows hold **no recipient, subject or body**: the enquiry they link to has
    those. `detail` is the server's reply passed through `describeSmtpError`,
    which replaces every email address, because refusals often quote the
    recipient. Keep it that way.
  - Rows carry `environment` (`VERCEL_ENV`, or `local` off Vercel) and each
    deployment shows only its own. Dev, preview and production share one
    database, and preview has no SMTP on purpose: without this, every preview
    build's skipped sends would alarm the live admin.
  - Recording and reading are best-effort: a failed write is logged and
    dropped, and a failed read shows no warning, so the log can never break a
    send or an admin page.
- Every email body is composed in this repo, so its layout is reviewable and
  changes in a commit: `app/lib/reply-email.ts` (admin reply to a client),
  `app/lib/enquiry-email.ts` (acknowledgement to the enquirer),
  `app/lib/signup-email.ts` (confirmation link), `app/lib/reset-email.ts`
  (password reset code) and `app/lib/firm-alert-email.ts` (alerts to the firm).
  Email clients are hostile: tables for structure, inline styles only, no
  `<style>` blocks, 600px width. Every interpolated value goes through
  `escapeHtml`, and every message ships a plain-text alternative (its absence is
  a spam signal).
- **The frame lives once, in `app/lib/email-layout.ts`** (`emailDocument` plus
  `paragraph`, `greeting`, `signOff`, `button`, `finePrint`, `textParagraphs`).
  A template supplies only its own blocks; do not paste the shell back into one.
  Extracted 2026-10-01 with the output of the four older templates checked
  unchanged apart from blank lines between tags. Every template has a
  `*.test.ts`; a new one gets one too.
- **Admin replies**: `app/admin/enquiries/actions.ts` posts the reply into the
  thread, then emails the client under `after()` so the send never blocks the UI.
  The composer carries an "Also email the client" checkbox (`EmailCopyToggle` in
  `chat-panel.tsx`, ticked by default). Unticked, the reply is portal-only and no
  send is attempted. It reads as `formData.get("email_copy") !== null`, because
  an unchecked checkbox is absent from FormData rather than false. The toggle
  lives in the chat-panel module, not the admin page, because it needs
  `useFormStatus` and that only works inside the form.
- There is deliberately **no "Reply by email" mailto button**. It was removed
  when the composer started emailing: two routes to the same action meant replies
  sent from a mail client never appeared in the thread.
  Recipient is `coalesce(profiles.email, enquiries.email)`, so an enquiry owned
  by an account goes to the address that account logs in with, and a guest
  enquiry falls back to the address typed on the form.
- The reply email is **greeting + the admin's text + firm name, and nothing
  else**: no quoted enquiry, no portal link, no timestamp. That is a product
  decision, not an oversight (asked and confirmed 2026-09-10). Do not "helpfully"
  append context to it.
- **Enquiry acknowledgements**: `app/contact/actions.ts` saves the row, then
  mails **the enquirer** under `after()` (`app/lib/enquiry-email.ts`,
  `ackHtml`/`ackText`). `replyTo` is left at the default (the firm's own
  address), so answering the acknowledgement reaches a human here. Best-effort:
  the DB row is the source of truth, so a refused send is logged and the
  submission still succeeds.
- **Firm alerts** (added 2026-10-01, reversing an earlier "no alert email"
  rule): the firm reads its Zoho inbox, not the admin badge, so three events
  email `notifyFirm` (`mailer.ts`, recipient `FIRM_NOTIFY_TO` or the Reply-To
  mailbox) under `after()`: a new enquiry (`app/contact/actions.ts`), a client
  message in the portal (`app/portal/actions.ts`) and a Founders Hub request
  (`app/toolkits/actions.ts`). Templates in `app/lib/firm-alert-email.ts`; each
  links into `/admin`. Before this, the firm was never emailed at Zoho: the
  EmailJS-era notification went to a Gmail address and was dropped in the SMTP
  move.
  - **An alert is a pointer, not a channel.** Reply-To stays the firm's own
    address and the alert says to answer from the admin portal, so the thread
    stays the one record (the same reason the mailto button went). Do not set
    the alert's Reply-To to the client. Asked and confirmed 2026-10-01.
  - **One alert per unread stretch** for portal messages: the action reads
    `ADMIN_UNREAD_SQL` before inserting and skips the alert when the thread was
    already unread for the admin (the new-enquiry alert or an earlier message
    covered it). This bounds an unthrottled, signed-in chat path so it cannot
    spend the mailbox's sending limit, which signup confirmations share. The
    alert says so, so a quiet inbox is never misread. Opening or replying in
    `/admin/enquiries` resets it.
  - Point `FIRM_NOTIFY_TO` at your own address when testing locally: dev and
    prod share one database and one mailbox.
- Historical trap, now fixed: the old EmailJS template's "To email" field read
  `{{email}}`, so the recipient was a dashboard field rather than an argument in
  code, and nothing surfaced a wrong one because the send returned 200 and the
  failure path only logged. Moving to SMTP removed the class of bug: who each
  message goes to is now visible in the source and reviewable in a commit.
- The reply email is a copy, not a channel: nothing parses inbound mail, so a
  client replying from their mail app reaches the mailbox but not the thread.
  Two-way would need an inbound provider writing a `sender = 'client'` row.
- **Every public write path** goes through the DB-backed fixed-window throttle
  in `app/lib/rate-limit.ts` (per IP **and** per normalised email): signup,
  contact, and the Founders Hub request form. Only SHA-256 identifiers are
  stored in `request_rate_limits`; never store raw IP/email throttle keys or
  replace this with per-process memory on serverless. Add a new public form and
  it gets `allowPublicAction` too: a per-email row count is not enough on its
  own, because varying the address defeats it. The table's own housekeeping
  delete runs outside the decision, so a failed cleanup can never lift a
  limit.
- `app/components/contact-form.tsx` is a 3-step wizard (topic → enquiry →
  details) but posts as **one native form**: every step's `<fieldset>` stays
  mounted and toggles via the `hidden` attribute, never conditional render —
  FormData only serialises mounted inputs, so unmounting a step would silently
  drop its fields from the submit. If you add a step, keep this mount-all/
  hide-inactive shape.

### Founders Hub (`/toolkits`)

- **The site never hosts a file.** No upload form, no storage bucket, no public
  download link — for memos, templates, tax/VAT forms, setup guides or anything
  else. This is a product decision, not a missing feature: do not add an upload
  path, a Supabase Storage bucket or a direct download link back.
- The catalogue **is** `app/lib/toolkit-content.ts` (a pure module, no DB).
  Adding a resource = adding an entry there. `toolkit-types.ts` holds the
  categories and the title→slug helper both the browser and the request route
  use.
- Fulfilment is manual: visitor requests on `/toolkits/request/[slug]` →
  row in `toolkit_requests` plus an alert email to the firm →
  a team member emails the file from their own mailbox → **Mark sent** in
  `/admin/toolkits`
  (`app/admin/toolkits/request-status-button.tsx`, which shows a pending
  spinner and a confirmation so the click is never silent).
- `toolkit_resources` and `toolkit_requests.resource_id` are **legacy**: kept
  for existing rows, read and written by nothing.

### Testing

- E2E via **Playwright** lives in `/e2e` (gitignored, installed `--no-save` — not a
  project dependency). Run: `npx playwright test --config e2e/playwright.config.ts`
  (spins up prod server on `:3100`). Specs: `site.spec.ts` (marketing pages,
  auth gating, login/signup/logout, role routing), `calculators.spec.ts` +
  `cgt.spec.ts` (public calculators + admin rate editors), `contact-wizard.spec.ts`
  (wizard steps, FAQ hints, validation), `admin-reply-email.spec.ts` (admin reply
  plus its email copy), `rental.spec.ts`, `stamp-duty.spec.ts`,
  `crypto.spec.ts` and `crypto-prices.spec.ts` (the three fintax calculators;
  the last one also checks the price cache, bad requests and the 429). The config captures every outbound email in a local SMTP
  sink (`e2e/smtp-sink.mjs`), so no mail leaves the machine; run `npm run build`
  first. `site.spec.ts` and `admin-reply-email.spec.ts` create and delete their
  own `pw-*@example.com` users and enquiries. `contact-wizard.spec.ts` still
  leaves `pw-wizard@example.com` enquiries behind: clean those up via Supabase
  MCP after a run.

---

## Collaboration & merge conflicts

Two contributors work in parallel on personal branches (`niaz`, `nidan`) that
both merge into `main`. Two rules keep them from colliding:

**Area ownership** — route work to the owner instead of both editing one file:

| Area | Owner (branch) |
|------|----------------|
| `/admin/**` (dashboard, enquiries inbox, rate editors) | Niaz (`niaz`) |
| `/portal/**` (client dashboard, settings) | Nidan (`nidan`) |
| Shared components (`app/components/dashboard-*.tsx`), `db/schema.sql`, marketing pages | Either — pull `main` immediately before touching, keep the change additive |

If a task needs a change in the other person's area, prefer a small PR against
their branch (or a chat ping) over editing it on your own branch.

**Resolving conflicts — compose, don't pick a side.** Past incident (PRs #13/#14):
a portal conflict was resolved by taking one branch's whole file, which silently
reverted the other side's redesign to `main` and a second, duplicate fix-PR
followed. The rule since:

- A conflict between a data-layer change and a presentation change is almost
  never either/or — produce the file both authors would have written together
  (e.g. new query **under** new UI).
- Never resolve with `--ours`/`--theirs` on a file the other side rewrote for a
  different reason; diff both sides against the merge-base first and list what
  each adds.
- Appended-list conflicts (icon maps, nav arrays) are always resolved as the
  union of both sides.
- After resolving: `npx tsc --noEmit`, `npm run lint`, `npm test`, `npm run build`
  must pass before pushing, and say in the merge-commit body which side won where
  and why.

---

## When to update this file

**You do NOT need to update `AGENTS.md` before every prompt.**

| Situation | Update AGENTS.md? | What to do instead |
|-----------|-------------------|-------------------|
| Starting a new feature | **No** | Describe feature in chat prompt |
| One feature done, starting another | **No** | New prompt with next task; Agent reads codebase |
| One-off task ("fix this button") | **No** | Just ask in chat |
| Agent keeps making same mistake | **Yes** | Add rule so it stops |
| New permanent convention (e.g. all forms use X) | **Yes** | Document here |
| Architecture or stack change | **Yes** | Update relevant sections |

**Rule of thumb:** `AGENTS.md` = things true for *all* future work. Chat prompt = what you want *right now*.

---

## Skills (optional)

Repo has design skills under `.claude/skills/` (UI, banners, design system). Use when task involves visual design or new marketing assets — not required for routine code changes.
