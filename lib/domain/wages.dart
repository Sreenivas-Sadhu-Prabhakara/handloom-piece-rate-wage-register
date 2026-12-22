/// The arithmetic of paying a weaver: what is due for pieces handed in, how
/// much of the advance may come out of it, and what is left to hand over.
///
/// Also the piece-rate vs minimum-wage comparison: a piece rate is fair only
/// if a weaver working the standard loom days for a piece earns at least the
/// daily minimum wage the user has entered.
library;

import 'register.dart';

/// A proposed (or, once written, actual) payment to one weaver.
class Settlement {
  const Settlement({
    required this.weaverId,
    required this.receipts,
    required this.grossPaise,
    required this.deductionPaise,
    required this.advanceOutstandingPaise,
    required this.maxRecoveryPaise,
    required this.recoveryPaise,
    required this.standardDaysCenti,
    this.deductionOverCapPaise = 0,
  });

  final String weaverId;

  /// The unpaid lots this payment settles, oldest first.
  final List<PieceReceipt> receipts;

  /// Rate × quantity over all [receipts].
  final int grossPaise;

  /// Quality deductions over all [receipts].
  final int deductionPaise;

  /// Advance owed by the weaver before this payment.
  final int advanceOutstandingPaise;

  /// The most of this payment that may go to the advance: the least of the
  /// advance owed, the user's share of [earnedPaise], and what the legal limit
  /// on [grossPaise] leaves after deductions.
  final int maxRecoveryPaise;

  /// What this payment actually recovers.
  final int recoveryPaise;

  /// Loom days the lots represent by their designs' norms, in hundredths;
  /// `0` when any design has no norm set.
  final int standardDaysCenti;

  /// How far [deductionPaise] alone passes the legal limit. The deductions are
  /// not lowered here: the user is told to carry this much to a later payment.
  final int deductionOverCapPaise;

  int get earnedPaise => grossPaise - deductionPaise;
  int get netPaise => earnedPaise - recoveryPaise;
  int get advanceAfterPaise => advanceOutstandingPaise - recoveryPaise;
  bool get isEmpty => receipts.isEmpty;

  /// Earnings per standard loom day, in paise; `null` when unknown.
  int? get effectiveDailyPaise => standardDaysCenti <= 0
      ? null
      : (earnedPaise * 100 + standardDaysCenti ~/ 2) ~/ standardDaysCenti;
}

/// The limits [settle] puts on advance recovery, in words.
String recoveryLimits(int capPercent) => [
  if (capPercent != legalDeductionCapPercent)
    'the advance can take at most $capPercent% of what was earned (set in '
        'settings)',
  if (capPercent <= legalDeductionCapPercent)
    'deductions and advance together can take at most '
        '$legalDeductionCapPercent% of gross wages',
].join(', and ');

/// Works out what one weaver is owed now.
///
/// [recoveryPaise] is the advance recovery the user wants; left out, the
/// largest allowed recovery is used. Asking for more than allowed, or a
/// negative amount, throws [RegisterException].
Settlement settle(Register register, String weaverId, {int? recoveryPaise}) {
  final receipts = register.unpaidReceipts(weaverId);
  var gross = 0, deduction = 0, days = 0;
  var daysKnown = receipts.isNotEmpty;
  for (final r in receipts) {
    gross += r.wagePaise;
    deduction += r.deductionPaise;
    if (r.daysPerUnitCenti <= 0) daysKnown = false;
    days += r.standardDaysCenti;
  }
  final owed = register.advanceOutstanding(weaverId);
  final capPercent = register.settings.maxRecoveryPercent.clamp(0, 100);
  // Floors, so no limit is ever exceeded by a rounding paisa.
  final share = (gross - deduction) * capPercent ~/ 100;
  final underLaw = gross * legalDeductionCapPercent ~/ 100 - deduction;
  // A share above the legal limit is the user's choice for self-employed
  // weavers, whom that limit does not cover.
  final lawApplies = capPercent <= legalDeductionCapPercent;
  final allowed = lawApplies && underLaw < share ? underLaw : share;
  final maxRecovery = owed <= 0 || allowed <= 0
      ? 0
      : (owed < allowed ? owed : allowed);
  final recovery = recoveryPaise ?? maxRecovery;
  if (recovery < 0) {
    throw const RegisterException('Recovery cannot be negative.');
  }
  if (recovery > maxRecovery) {
    throw RegisterException(
      owed <= 0
          ? 'There is no advance to recover.'
          : 'Too much: ${recoveryLimits(capPercent)}.',
    );
  }
  return Settlement(
    weaverId: weaverId,
    receipts: receipts,
    grossPaise: gross,
    deductionPaise: deduction,
    advanceOutstandingPaise: owed,
    maxRecoveryPaise: maxRecovery,
    recoveryPaise: recovery,
    standardDaysCenti: daysKnown ? days : 0,
    deductionOverCapPaise: lawApplies && underLaw < 0 ? -underLaw : 0,
  );
}

/// Turns a settlement into the payment line that records it, and bumps the
/// slip number. Throws if there is nothing to pay for.
Register recordPayment(
  Register register,
  Settlement s, {
  required String paymentId,
  required String date,
  PaymentMode mode = PaymentMode.cash,
  String note = '',
}) {
  if (s.isEmpty) {
    throw const RegisterException('No pieces are waiting to be paid for.');
  }
  // Re-derive against the current register so a stale screen cannot pay
  // twice for the same lot or recover more than is allowed now.
  final fresh = settle(register, s.weaverId, recoveryPaise: s.recoveryPaise);
  if (fresh.receipts.length != s.receipts.length ||
      fresh.grossPaise != s.grossPaise) {
    throw const RegisterException(
      'The register changed; review the payment again.',
    );
  }
  final slipNo = register.settings.nextSlipNo;
  final payment = Payment(
    id: paymentId,
    weaverId: s.weaverId,
    date: date,
    note: note,
    slipNo: slipNo,
    receiptIds: [for (final r in fresh.receipts) r.id],
    grossPaise: fresh.grossPaise,
    deductionPaise: fresh.deductionPaise,
    recoveryPaise: fresh.recoveryPaise,
    netPaise: fresh.netPaise,
    mode: mode,
  );
  return register
      .withEntry(payment)
      .copyWith(settings: register.settings.copyWith(nextSlipNo: slipNo + 1));
}

/// Rebuilds the settlement a written payment came from, so its slip can be
/// printed again exactly as it was.
Settlement settlementOf(Register register, Payment p) {
  final receipts = [
    for (final id in p.receiptIds)
      if (register.entryById(id) case final PieceReceipt r) r,
  ];
  // Advance owed just before this payment = owed now + recovered by this and
  // every later payment − advances given after it.
  final at = register.entries.indexWhere((e) => e.id == p.id);
  var owedBefore = register.advanceOutstanding(p.weaverId);
  for (var i = at; i < register.entries.length; i++) {
    final e = register.entries[i];
    if (e.weaverId != p.weaverId) continue;
    if (e is Payment) owedBefore += e.recoveryPaise;
    if (e is Advance) owedBefore -= e.amountPaise;
  }
  var days = 0;
  var daysKnown = receipts.isNotEmpty;
  for (final r in receipts) {
    if (r.daysPerUnitCenti <= 0) daysKnown = false;
    days += r.standardDaysCenti;
  }
  return Settlement(
    weaverId: p.weaverId,
    receipts: receipts,
    grossPaise: p.grossPaise,
    deductionPaise: p.deductionPaise,
    advanceOutstandingPaise: owedBefore,
    maxRecoveryPaise: p.recoveryPaise,
    recoveryPaise: p.recoveryPaise,
    standardDaysCenti: daysKnown ? days : 0,
  );
}

enum WageCheck {
  /// No minimum wage entered, or no loom-days norm on the design.
  unknown,
  meets,
  below,
}

/// Does [ratePaise] for one unit that takes [daysPerUnitCenti] loom days pay
/// at least [minDailyWagePaise] a day?
WageCheck checkRate({
  required int ratePaise,
  required int daysPerUnitCenti,
  required int minDailyWagePaise,
}) {
  if (minDailyWagePaise <= 0 || daysPerUnitCenti <= 0) return WageCheck.unknown;
  // rate / (days/100) >= min  ⇔  rate × 100 >= min × days, in integers.
  return ratePaise * 100 >= minDailyWagePaise * daysPerUnitCenti
      ? WageCheck.meets
      : WageCheck.below;
}

/// The piece rate that pays exactly the daily minimum, rounded up to the
/// paisa; `null` when it cannot be worked out.
int? minimumPieceRatePaise({
  required int daysPerUnitCenti,
  required int minDailyWagePaise,
}) {
  if (minDailyWagePaise <= 0 || daysPerUnitCenti <= 0) return null;
  return (minDailyWagePaise * daysPerUnitCenti + 99) ~/ 100;
}

/// The same check over a settlement: did the earned amount, spread over the
/// standard loom days of the lots, reach the daily minimum?
WageCheck checkSettlement(Settlement s, int minDailyWagePaise) {
  if (minDailyWagePaise <= 0 || s.standardDaysCenti <= 0) {
    return WageCheck.unknown;
  }
  return s.earnedPaise * 100 >= minDailyWagePaise * s.standardDaysCenti
      ? WageCheck.meets
      : WageCheck.below;
}

/// One row of the home screen.
class WeaverPosition {
  const WeaverPosition({
    required this.weaver,
    required this.duePaise,
    required this.advancePaise,
    required this.yarnGrams,
    required this.unpaidLots,
  });

  final Weaver weaver;

  /// Net payable now, at the largest allowed recovery.
  final int duePaise;
  final int advancePaise;
  final int yarnGrams;
  final int unpaidLots;
}

/// Every weaver's position, most money due first, then by name.
List<WeaverPosition> positions(Register r) {
  final out = [
    for (final w in r.weavers)
      () {
        final s = settle(r, w.id);
        return WeaverPosition(
          weaver: w,
          duePaise: s.netPaise,
          advancePaise: s.advanceOutstandingPaise,
          yarnGrams: r.yarnBalanceGrams(w.id),
          unpaidLots: s.receipts.length,
        );
      }(),
  ];
  out.sort((a, b) {
    final c = b.duePaise.compareTo(a.duePaise);
    return c != 0
        ? c
        : a.weaver.name.toLowerCase().compareTo(b.weaver.name.toLowerCase());
  });
  return out;
}
