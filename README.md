# Handloom Piece-Rate Wage Register

An offline Android app for master weavers, handloom societies and powerloom owners with
outworkers. Register each weaver with their **e-Shram UAN** and **Pehchan** weaver ID, issue
yarn, record the sarees or metres received, compute piece-rate dues net of cash advances, and
print a numbered payment slip — in place of the diary nobody else can read.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) · explainer site:
<https://sreenivas-sadhu-prabhakara.github.io/handloom-piece-rate-wage-register/>

## What it does

- **Weaver roll** — name, village, phone, e-Shram UAN (12 digits, shape-checked, unique,
  masked on slips) and Pehchan ID (stored as printed on the card).
- **Designs and rates** — per piece (saree, dupatta) or per metre; optional yarn norm (kg per
  unit) and loom days per unit.
- **Register lines** — yarn issued / returned, pieces received (with a defect deduction and
  its reason), cash advances, payments. The rate, yarn norm and loom days are copied onto each
  receipt, so a later rate change never rewrites earned wages.
- **Dues** — rate × quantity for every unpaid lot (exact paise, half-up rounding), less
  quality deductions, less advance recovery. Deductions and recovery together stop at 50% of the
  gross wages, the limit for employees. You can set a lower share of earnings for advances, or
  one above 50%, which turns that limit off for self-employed weavers. The user may recover less
  at payment time, never more. Where the deductions alone pass 50%, the app says by how much and
  how to carry the rest to a later payment.
- **Payment slip** — running slip number, every lot, deductions, net in figures and in words,
  advance before and after, yarn still with the weaver, signature lines. Plain 42-column text
  that prints on a 58 mm thermal roll or goes out through the share sheet. Paid lines lock, and
  reprints rebuild the slip exactly as it was.
- **Yarn balance** — issued − returned − (quantity received × design's yarn norm).
- **Minimum-wage check** — each design's rate and each payment, spread over standard loom days,
  against the daily minimum wage *you* enter; shows the rate that would meet it.
- **CSV export** — weaver roll with IDs and positions; every register line.

Worked example (also on the explainer page and in `test/fixtures.dart`): 2 silk sarees at
₹1,800 (₹100 defect deduction) + 12.25 m cotton at ₹45.50 = ₹4,157.38 gross, ₹4,057.38 earned;
deductions and recovery may take ₹2,078.69 together (50% of gross), so ₹1,978.69 of a ₹3,000
advance is recovered; **₹2,078.69 paid**, ₹1,021.31 still owed, 0.120 kg yarn still with the
weaver.

## Who it's for

Master weavers and handloom societies in India who give yarn and advances to home-based
weavers and pay them per saree or per metre; powerloom owners with outworkers. Built for a
cheap Android phone at a workshop table: large type, no account, no setup beyond your designs.

## The named rules it implements

| Rule / scheme | What the app does with it | What is left to you |
| --- | --- | --- |
| **e-Shram** (Ministry of Labour and Employment) | Records the 12-digit UAN, checks it is 12 digits, prevents duplicates, masks it on slips | Registration and verification on the e-Shram portal |
| **Pehchan** card for handloom weavers (Office of the Development Commissioner for Handlooms) | Records the ID as printed (letters, digits, `/`, `-`, up to 30 characters) | Checking the card is genuine |
| **Code on Wages, 2019**, sections 5–9 — minimum wages, notified by each state; in force since 21 November 2025, when it replaced the Minimum Wages Act, 1948 ([Wages (Central) Rules, 2026](https://prsindia.org/files/bills_acts/bills_parliament/2026/Wages_Rules_2026.pdf); [repeal](https://www.cyrilshroff.com/wp-content/uploads/2026/05/Client-Alert-Labour-Codes-Implementation-of-Rules.pdf)) | Compares each piece rate (and each payment) per standard loom day with your figure; computes the rate that meets it | Entering the current notified daily rate for your state and category — **check current rules** |
| **Code on Wages, 2019**, section 18 — all deductions in a wage period, advance recovery included, take at most **50%** of that period's wages; the excess waits for later periods. In force since 21 November 2025 ([source](https://www.taxmann.com/post/blog/wages-central-rules-2026-code-on-wages-chapter-wise-guide/)) | Treats each payment as one wage period: quality deductions plus recovery stop at 50% of its gross wages. Warns when the deductions alone pass it. Points out a saved limit above 50% and offers 50% on one tap | Whether your weavers are employees. This limit is for employees; a self-employed outworker is not covered by it, and a share above 50% in settings turns it off |
| Handloom welfare schemes (e.g. Handloom Weavers' Comprehensive Welfare Scheme) | Exports the weaver roll with IDs for an enrolment drive | Eligibility and enrolment |

The 50% limit is the only legal figure built in
(`legalDeductionCapPercent` in `lib/domain/register.dart`). The Payment of Wages Act, 1936,
section 7(3), already had the same 50% before 21 November 2025, for the workplaces it covered (75%
where part went to a co-operative society; [text](https://www.advocatekhoj.com/library/bareacts/paymentofwages/7.php)),
so the limit does not depend on the date of the payment. Rules checked on 22 December 2026.

**Changed on 22 December 2026:** earlier versions took quality deductions off first and then
allowed 50% of *what was left* for the advance, so a weaver could be paid less than half of the
wages earned. Payments already recorded keep their figures and reprint as they were. A share you
had saved other than 50% keeps its meaning: a part of what was earned, for the advance.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected Android phone or emulator

flutter test                # domain rules + a widget test of the whole pay flow
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release
```

Layout:

```
lib/domain/   pure Dart, no Flutter imports (a test enforces it)
  money.dart     paise / quantity / gram parsing and formatting, rupees in words
  ids.dart       e-Shram UAN and Pehchan ID checks, masking
  register.dart  weavers, designs, register lines, locking, JSON
  wages.dart     settlement, advance recovery cap, payment, minimum-wage check
  slip.dart      the payment slip text
  export.dart    CSV exports
lib/data/     one JSON document in shared_preferences
lib/ui/       screens
test/         unit tests per rule + widget smoke test
docs/         explainer site (GitHub Pages)
```

Dependencies: `shared_preferences` (local storage) and `share_plus` (hand a slip or CSV to the
user's own printer, chat or mail app). Nothing else at runtime.

## Scope and accuracy — what it does NOT do

- **No cloud, no sync, no backup.** The register lives on one phone. Export the CSVs regularly;
  if the phone is lost, so is the register. A corrupt stored document is set aside under a
  separate key rather than overwritten.
- **No online checks.** It does not register anyone on e-Shram or any scheme and cannot verify
  a UAN or Pehchan ID.
- **No built-in minimum wage.** It does not know any state's rate; that is your input. It does
  not decide whether a weaver is an employee or self-employed, and does not check whether a
  quality deduction is allowed at all, or the notice it needs. The minimum-wage check is an indication
  based on the loom-days norm you set, not a legal determination.
- **Not payroll.** No PF, ESI, bonus, gratuity, TDS or GST.
- **No direct printing.** Slips are shared to a printer app (or copied); there is no printer
  driver in the app.
- **Payments are final.** A payment and every line before it for that weaver are locked; correct
  mistakes with a new line (e.g. a new advance). Unlocked lines can be deleted.
- **Pieces are whole; metres take two decimals; yarn takes grams.** Rounding is half-up to the
  paisa on rate × quantity; the recovery cap is rounded down so it is never exceeded.
- **One master weaver per phone, English interface, Android only** (iOS was not built or tested).
- **Deductions over the limit are not split for you.** The app warns; you lower the deduction on
  the lot and enter the rest as an advance, which later payments then recover. A lot that is
  deleted and entered again takes the design's rate of that day, so check the rate first.
- Calls made while building: Pehchan IDs are not format-checked because the card
  format could not be confirmed.

MIT licensed.
