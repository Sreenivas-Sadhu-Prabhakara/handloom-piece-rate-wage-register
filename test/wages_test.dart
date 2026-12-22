import 'package:flutter_test/flutter_test.dart';
import 'package:handloom_wage_register/domain/register.dart';
import 'package:handloom_wage_register/domain/wages.dart';

import 'fixtures.dart';

void main() {
  group('the worked example', () {
    final r = workedExample();
    final s = settle(r, 'w1');

    test('gross, deductions and earnings', () {
      expect(s.receipts.map((e) => e.id), ['rc1', 'rc2']);
      expect(s.grossPaise, 360000 + 55738); // ₹3,600 + ₹557.38
      expect(s.deductionPaise, 10000);
      expect(s.earnedPaise, 405738);
    });

    test('deductions and recovery together stop at 50% of gross wages', () {
      expect(s.advanceOutstandingPaise, 300000);
      expect(s.maxRecoveryPaise, 197869); // floor(415738 / 2) - 10000
      expect(s.recoveryPaise, 197869);
      expect(s.netPaise, 207869); // half of the gross wages
      expect(s.advanceAfterPaise, 102131);
      expect(s.deductionOverCapPaise, 0);
    });

    test('the user may recover less, never more', () {
      final less = settle(r, 'w1', recoveryPaise: 190000);
      expect(less.netPaise, 215738);
      expect(less.advanceAfterPaise, 110000);
      expect(
        () => settle(r, 'w1', recoveryPaise: 197870),
        throwsA(isA<RegisterException>()),
      );
      expect(
        () => settle(r, 'w1', recoveryPaise: -1),
        throwsA(isA<RegisterException>()),
      );
    });

    test('loom days and the effective daily wage', () {
      // 2 × 4.5 days + 12.25 m × 0.25 days (3.0625 → 3.06) = 12.06 days.
      expect(s.standardDaysCenti, 1206);
      expect(s.effectiveDailyPaise, 33643); // ₹4,057.38 / 12.06 days
      expect(checkSettlement(s, 45000), WageCheck.below);
      expect(checkSettlement(s, 33000), WageCheck.meets);
      expect(checkSettlement(s, 0), WageCheck.unknown);
    });
  });

  test('recovery never exceeds the advance owed', () {
    final r = workedExample().copyWith(
      settings: const Settings(maxRecoveryPercent: 100),
    );
    final s = settle(r, 'w1');
    expect(s.recoveryPaise, 300000);
    expect(s.netPaise, 105738);
    expect(s.advanceAfterPaise, 0);
  });

  group('quality deductions against the 50% cap', () {
    // One saree at ₹1,800: the cap is ₹900.
    Settlement withDeduction(int paise, {int advance = 100000}) => settle(
      const Register()
          .withWeaver(lakshmi)
          .withEntry(
            Advance(
              id: 'a',
              weaverId: 'w1',
              date: '2026-12-01',
              amountPaise: advance,
            ),
          )
          .withEntry(receiptOf(saree, 100, id: 'r', deductionPaise: paise)),
      'w1',
    );

    test('one paisa under, at and over the cap', () {
      expect(withDeduction(89999).recoveryPaise, 1);
      expect(withDeduction(89999).netPaise, 90000);
      expect(withDeduction(90000).recoveryPaise, 0);
      expect(withDeduction(90000).netPaise, 90000);
      expect(withDeduction(90000).deductionOverCapPaise, 0);
      expect(withDeduction(90001).recoveryPaise, 0);
      expect(withDeduction(90001).deductionOverCapPaise, 1);
    });

    test('moving the excess to an advance pays exactly half', () {
      final over = withDeduction(120000);
      expect(over.deductionOverCapPaise, 30000);
      expect(over.netPaise, 60000);
      final fixed = withDeduction(90000, advance: 130000);
      expect(fixed.deductionOverCapPaise, 0);
      expect(fixed.netPaise, 90000);
      expect(fixed.advanceAfterPaise, 130000);
    });
  });

  test('a saved share other than 50% keeps the meaning it was saved with', () {
    Settlement at(int percent, int deduction) => settle(
      Register(settings: Settings(maxRecoveryPercent: percent))
          .withWeaver(lakshmi)
          .withEntry(
            const Advance(
              id: 'a',
              weaverId: 'w1',
              date: '2026-12-01',
              amountPaise: 500000,
            ),
          )
          .withEntry(receiptOf(saree, 100, id: 'r', deductionPaise: deduction)),
      'w1',
    );

    // 20% of the ₹1,300 earned; the law's ₹900 less ₹500 is higher.
    expect(at(20, 50000).recoveryPaise, 26000);
    // ₹500 is more than 20% of gross but under the law's 50%: no warning.
    expect(at(20, 50000).deductionOverCapPaise, 0);
    // The law's limit is the lower one here: ₹900 less ₹800.
    expect(at(20, 80000).recoveryPaise, 10000);
    expect(at(20, 90001).recoveryPaise, 0);
    expect(at(20, 90001).deductionOverCapPaise, 1);
    // Above 50% is for self-employed weavers: 70% of the ₹1,300 earned.
    expect(at(70, 50000).recoveryPaise, 91000);
    expect(at(70, 100000).deductionOverCapPaise, 0);
  });

  test('a payment saved under the old cap opens and reprints unchanged', () {
    // Written by the published version: ₹100 deducted, then 50% of the rest.
    final json = workedExample().toJson();
    (json['entries']! as List).add({
      'type': 'payment',
      'id': 'old',
      'weaverId': 'w1',
      'date': '2026-12-08',
      'note': '',
      'slipNo': 1,
      'receiptIds': ['rc1', 'rc2'],
      'grossPaise': 415738,
      'deductionPaise': 10000,
      'recoveryPaise': 202869,
      'netPaise': 202869,
      'mode': 'cash',
    });
    final r = Register.fromJson(json);
    expect(r.advanceOutstanding('w1'), 97131);
    final again = settlementOf(r, r.entryById('old')! as Payment);
    expect(again.recoveryPaise, 202869);
    expect(again.netPaise, 202869);
    expect(again.advanceAfterPaise, 97131);
    expect(r.toJson(), json);
  });

  test('no advance, no recovery', () {
    final r = const Register()
        .withWeaver(lakshmi)
        .withEntry(receiptOf(saree, 100, id: 'r1'));
    final s = settle(r, 'w1');
    expect(s.maxRecoveryPaise, 0);
    expect(s.netPaise, 180000);
    expect(
      () => settle(r, 'w1', recoveryPaise: 1),
      throwsA(isA<RegisterException>()),
    );
  });

  group('recording a payment', () {
    final r0 = workedExample();
    final s = settle(r0, 'w1', recoveryPaise: 190000);
    final r1 = recordPayment(
      r0,
      s,
      paymentId: 'pay1',
      date: '2026-12-08',
      mode: PaymentMode.upi,
    );
    final p = r1.entryById('pay1')! as Payment;

    test('writes the slip and advances the slip number', () {
      expect(p.slipNo, 1);
      expect(p.receiptIds, ['rc1', 'rc2']);
      expect(p.netPaise, 215738);
      expect(p.recoveryPaise, 190000);
      expect(r1.settings.nextSlipNo, 2);
    });

    test('settles the lots and reduces the advance', () {
      expect(r1.unpaidReceipts('w1'), isEmpty);
      expect(r1.advanceOutstanding('w1'), 110000);
      expect(r1.totalPaid('w1'), 215738);
      expect(settle(r1, 'w1').netPaise, 0);
    });

    test('the same settlement cannot be paid twice', () {
      expect(
        () => recordPayment(r1, s, paymentId: 'pay2', date: '2026-12-08'),
        throwsA(isA<RegisterException>()),
      );
    });

    test('nothing to pay is refused', () {
      expect(
        () => recordPayment(
          r1,
          settle(r1, 'w1'),
          paymentId: 'pay2',
          date: '2026-12-08',
        ),
        throwsA(isA<RegisterException>()),
      );
    });

    test('paid lines are locked; later lines are not', () {
      final r2 = r1.withEntry(receiptOf(saree, 100, id: 'rc3'));
      expect(r2.isLocked(r2.entryById('rc1')!), isTrue);
      expect(r2.isLocked(r2.entryById('a1')!), isTrue);
      expect(r2.isLocked(p), isTrue);
      expect(r2.isLocked(r2.entryById('rc3')!), isFalse);
      expect(() => r2.withoutEntry('rc1'), throwsA(isA<RegisterException>()));
      expect(r2.withoutEntry('rc3').entryById('rc3'), isNull);
    });

    test('a reprint rebuilds the settlement as it was', () {
      final later = r1
          .withEntry(
            const Advance(
              id: 'a2',
              weaverId: 'w1',
              date: '2026-12-09',
              amountPaise: 50000,
            ),
          )
          .withEntry(receiptOf(saree, 100, id: 'rc3'));
      final again = settlementOf(later, p);
      expect(again.advanceOutstandingPaise, 300000);
      expect(again.advanceAfterPaise, 110000);
      expect(again.netPaise, 215738);
      expect(again.receipts.length, 2);
    });
  });

  group('piece rate vs daily minimum wage', () {
    test('₹1,800 for 4.5 days is ₹400 a day', () {
      expect(
        checkRate(
          ratePaise: 180000,
          daysPerUnitCenti: 450,
          minDailyWagePaise: 45000,
        ),
        WageCheck.below,
      );
      expect(
        checkRate(
          ratePaise: 180000,
          daysPerUnitCenti: 450,
          minDailyWagePaise: 40000,
        ),
        WageCheck.meets,
      );
      expect(
        minimumPieceRatePaise(daysPerUnitCenti: 450, minDailyWagePaise: 45000),
        202500,
      );
    });
    test('rounds the floor rate up, never down', () {
      // ₹333.33 × 0.33 days = ₹109.9989 → ₹110.00
      expect(
        minimumPieceRatePaise(daysPerUnitCenti: 33, minDailyWagePaise: 33333),
        11000,
      );
    });
    test('unknown without a norm or a minimum', () {
      expect(
        checkRate(ratePaise: 1, daysPerUnitCenti: 0, minDailyWagePaise: 45000),
        WageCheck.unknown,
      );
      expect(
        checkRate(ratePaise: 1, daysPerUnitCenti: 100, minDailyWagePaise: 0),
        WageCheck.unknown,
      );
    });
  });

  test('home-screen positions: most due first', () {
    final r = workedExample()
        .withWeaver(const Weaver(id: 'w2', name: 'Anand'))
        .withEntry(receiptOf(saree, 300, id: 'r9', weaverId: 'w2'));
    final rows = positions(r);
    expect(rows.map((p) => p.weaver.name), ['Anand', 'Lakshmi']);
    expect(rows.first.duePaise, 540000);
    expect(rows.last.yarnGrams, 120);
  });
}
