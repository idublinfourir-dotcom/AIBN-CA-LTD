/* English copy for the stamp-duty calculator, the "en" block of aibn-irish-fintax
   app/lib/messages/stamp-duty.ts at HEAD. Ca-Farm has no translations, so only the
   English is kept, under the same keys, to keep a resync a plain diff. */

export const stampDutyMessages = {
  meta: {
    title: "Ireland Stamp Duty Calculator: stamp duty on a home or other property",
    description: "Work out the stamp duty on buying a home, land or commercial property in Ireland: 1% to €1 million, 2% to €1.5 million and 6% above for homes, 7.5% for other property, with the VAT on a new home taken out. Republic of Ireland.",
  },
  crumb: "Stamp duty",
  title: "Stamp duty calculator",
  lede: "Work out the stamp duty on buying a home, land or commercial property in Ireland, band by band, with the VAT on a new home taken out first.",
  budgetNote: "Budget 2027 did not change stamp duty on property, so these rates apply in 2026 and 2027.",
  notes: [
    { title: "Homes: 1%, 2% and 6%", body: "1% on the first {b1} of the price, 2% on the part between {b1} and {b2}, and 6% on anything above {b2}. Each rate applies only to its own slice. There is no first-time buyer exemption: every buyer pays the same rates." },
    { title: "Other property: 7.5%", body: "Land, sites, shops and offices pay 7.5% of the whole price. A flat over a shop, or a house with more than one acre of grounds, is split: the home part at the home rates, the rest at 7.5%." },
    { title: "Pay within 44 days", body: "The buyer files a stamp duty return on ROS and pays within 44 days of signing the deed; a solicitor usually does this. A late return adds a surcharge of 5% or 10% of the duty, plus interest." },
  ],
  introTitle: "How it works.",
  introBody: "Enter the price and the kind of property. Stamp duty is never charged on VAT, so for a new home the VAT is taken out of the price first.",
  kind: "What are you buying?",
  kinds: { residential: "A home", nonResidential: "Other property", mixed: "Both (mixed use)" },
  kindHints: {
    residential: "A house or apartment, with up to one acre of grounds. Buying more than one home in the same deal? Enter the total: the bands apply to the whole deal.",
    nonResidential: "Land, farmland, sites, shops, offices and other commercial property.",
    mixed: "Part home, part not: a flat over a shop, or a house with more than one acre. Each part is taxed at its own rate.",
  },
  price: "Purchase price",
  priceHint: "The price agreed, or the market value if it is a gift.",
  priceHintNoVat: "The price agreed, or the market value if it is a gift. Leave out any VAT: no stamp duty is charged on it.",
  newHome: "New or second-hand?",
  vats: { none: "Second-hand", house: "New house", apartment: "New apartment" },
  vatHints: {
    none: "A home bought from its owner, not from a builder, has no VAT in the price.",
    house: "A new house from a builder has {rate} VAT in the price. Stamp duty is charged on the price without it.",
    apartment: "A new apartment has {rate} VAT in the price until the end of 2030 when its building has two or more floors and at least three apartments sharing an entrance. If not, the VAT is 13.5%: choose New house.",
  },
  homePart: "Part of the price for the home",
  homePartHint: "The home and up to one acre of grounds. Split the price fairly, for example on a valuer's figures, and keep a record of how you did it.",
  totalHeading: "Stamp duty to pay",
  ofPrice: "{rate} of the price",
  breakdown: "How it is worked out",
  rows: {
    price: "Purchase price",
    vat: "VAT in the price ({rate})",
    exVat: "Price without VAT",
    homePart: "Home part",
    otherPart: "Other part",
    slice: "{amount} at {rate}",
    rounding: "Rounded down to the whole euro",
    total: "Stamp duty",
  },
  notIncluded: "Not included",
  notIncludedBody: "Reliefs and special rates: farm reliefs (young trained farmer, farm consolidation), land passed between close relatives (consanguinity relief), the 1% and 2% rates for three or more apartments in one block, the 15% rate when buying 10 or more houses in a year, leases, shares, and refunds for building homes on land you bought.",
  footnote: "Linked purchases from the same seller count together for the bands. The figures are for a deed signed on or after 2 October 2024.",
};
