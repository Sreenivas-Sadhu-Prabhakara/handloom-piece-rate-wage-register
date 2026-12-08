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
  quality deductions, less advance recovery capped at a percentage of earnings that you set;
  the user may recover less at payment time, never more.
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
₹2,000 of a ₹3,000 advance recovered; **₹2,057.38 paid**, ₹1,000 still owed, 0.120 kg yarn
still with the weaver.

## Who it's for

Master weavers and handloom societies in India who give yarn and advances to home-based
weavers and pay them per saree or per metre; powerloom owners with outworkers. Built for a
cheap Android phone at a workshop table: large type, no account, no setup beyond your designs.

## The named rules it implements

| Rule / scheme | What the app does with it | What is left to you |
| --- | --- | --- |
| **e-Shram** (Ministry of Labour and Employment) | Records the 12-digit UAN, checks it is 12 digits, prevents duplicates, masks it on slips | Registration and verification on the e-Shram portal |
| **Pehchan** card for handloom weavers (Office of the Development Commissioner for Handlooms) | Records the ID as printed (letters, digits, `/`, `-`, up to 30 characters) | Checking the card is genuine |
| **Minimum Wages Act, 1948 / Code on Wages, 2019** — state-notified minimum wages | Compares each piece rate (and each payment) per standard loom day with your figure; computes the rate that meets it | Entering the current notified daily rate for your state and category — **check current rules** |
| Limits on wage deductions and advance recovery | Caps recovery at a user-set percentage of earnings (default 50%) and never exceeds the advance owed | Setting the percentage that applies — **check current rules** |
| Handloom welfare schemes (e.g. Handloom Weavers' Comprehensive Welfare Scheme) | Exports the weaver roll with IDs for an enrolment drive | Eligibility and enrolment |

No section numbers, form numbers or rates are built in: every legal figure is a parameter.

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
- **No built-in legal rates.** It does not know any state's minimum wage or the recovery limit
  that applies to your weavers; both are your inputs. The minimum-wage check is an indication
  based on the loom-days norm you set, not a legal determination.
- **Not payroll.** No PF, ESI, bonus, gratuity, TDS or GST.
- **No direct printing.** Slips are shared to a printer app (or copied); there is no printer
  driver in the app.
- **Payments are final.** A payment and every line before it for that weaver are locked; correct
  mistakes with a new line (e.g. a new advance). Unlocked lines can be deleted.
- **Pieces are whole; metres take two decimals; yarn takes grams.** Rounding is half-up to the
  paisa on rate × quantity; the recovery cap is rounded down so it is never exceeded.
- **One master weaver per phone, English interface, Android only** (iOS was not built or tested).
- Calls made while building: the deduction/recovery cap default of 50% is a conservative
  starting value, not a statement of law; Pehchan IDs are not format-checked because the card
  format could not be confirmed.

MIT licensed.
