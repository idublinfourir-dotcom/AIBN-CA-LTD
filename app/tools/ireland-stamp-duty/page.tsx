import type { Metadata } from "next";
import { Breadcrumbs, Container, PageHero } from "../../components/ui";
import { ContactCta } from "../../components/sections";
import { CalculatorTabs } from "../../components/calculator-tabs";
import { IrelandStampDutyCalculator } from "../../components/ireland-stamp-duty-calculator";
import { RESIDENTIAL_BANDS } from "../../lib/ireland-stamp-duty";
import { stampDutyMessages as t } from "../../lib/messages/stamp-duty";
import { CalculatorFrame } from "../../components/calculator-fields";

export const metadata: Metadata = t.meta;

const eur = new Intl.NumberFormat("en-IE", { style: "currency", currency: "EUR", maximumFractionDigits: 0 });
const bands = (s: string) =>
  s.replaceAll("{b1}", eur.format(RESIDENTIAL_BANDS[0].upTo)).replaceAll("{b2}", eur.format(RESIDENTIAL_BANDS[1].upTo));

/* The rates are statute, in ireland-stamp-duty.ts: no database read. It sits
   with the tax calculators, where aibn-irish-fintax moved it on 27 Nov 2026. */
export default function IrelandStampDutyPage() {
  return (
    <>
      <PageHero
        image="deskFinance"
        breadcrumb={<Breadcrumbs items={[{ label: "Home", href: "/" }, { label: "Tools" }, { label: t.crumb }]} />}
        title={t.title}
        lede={t.lede}
      />

      <Container className="py-16 sm:py-20">
        <CalculatorTabs current="/tools/ireland-stamp-duty" />

        <CalculatorFrame>
          <IrelandStampDutyCalculator />
        </CalculatorFrame>

        <p className="mt-6 text-sm leading-6 text-muted">{t.budgetNote}</p>

        <div className="mt-12 grid gap-6 sm:grid-cols-3">
          {t.notes.map((note) => (
            <div key={note.title} className="rounded-none border border-line bg-surface p-6">
              <h2 className="font-display text-base font-medium tracking-tight text-ink">{note.title}</h2>
              <p className="mt-2 text-sm leading-6 text-muted">{bands(note.body)}</p>
            </div>
          ))}
        </div>
      </Container>

      <ContactCta />
    </>
  );
}
