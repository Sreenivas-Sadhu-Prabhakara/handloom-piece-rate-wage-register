import 'package:flutter_test/flutter_test.dart';
import 'package:handloom_wage_register/domain/export.dart';
import 'package:handloom_wage_register/domain/register.dart';
import 'package:handloom_wage_register/domain/slip.dart';
import 'package:handloom_wage_register/domain/wages.dart';

import 'fixtures.dart';

void main() {
  final r0 = workedExample();
  final r = recordPayment(
    r0,
    settle(r0, 'w1', recoveryPaise: 200000),
    paymentId: 'pay1',
    date: '2026-12-08',
  );
  final p = r.entryById('pay1')! as Payment;

  test('the slip carries every figure and masks the UAN', () {
    final slip = buildSlip(r, p);
    expect(slip, contains('No. 000001'));
    expect(slip, contains('Sri Handlooms'));
    expect(slip, contains('Weaver: Lakshmi'));
    expect(slip, contains('e-Shram UAN: XXXX XXXX 9012'));
    expect(slip, isNot(contains('123456789012')));
    expect(slip, contains('Pehchan ID: PH-2023-0042'));
    expect(slip, contains('2 pieces x ₹1,800.00'));
    expect(slip, contains('12.25 metres x ₹45.50'));
    expect(slip, contains('less: weft float'));
    expect(slip, contains('₹4,157.38'));
    expect(slip, contains('-₹2,000.00'));
    expect(slip, contains('NET PAID (Cash)'));
    expect(slip, contains('₹2,057.38'));
    expect(
      slip,
      contains('Rupees two thousand fifty-seven and thirty-eight paise only'),
    );
    expect(slip, contains('Advance still owed'));
    expect(slip, contains('₹1,000.00'));
    expect(slip, contains('0.120 kg'));
  });

  test('every slip line fits the slip width', () {
    for (final line in buildSlip(r, p).split('\n')) {
      // The words line may wrap on the printer; every figure line must fit.
      if (line.startsWith('Rupees')) continue;
      expect(line.length, lessThanOrEqualTo(slipWidth), reason: line);
    }
  });

  test('the weaver roll lists IDs and positions', () {
    final csv = weaverRollCsv(r);
    final lines = csv.trim().split('\r\n');
    expect(lines.first, startsWith('name,village,phone,e_shram_uan'));
    expect(
      lines[1],
      'Lakshmi,Pochampally,,123456789012,PH-2023-0042,2057.38,0.00,1000.00,0.120',
    );
  });

  test('the line export has one row per line', () {
    final lines = registerLinesCsv(r).trim().split('\r\n');
    expect(lines.length, 1 + r.entries.length);
    expect(lines.last, contains('payment'));
    expect(lines.last, contains('2057.38'));
    expect(lines[3], contains('weft float'));
  });

  test('CSV cells are quoted and formula-safe', () {
    expect(csvCell('a,b'), '"a,b"');
    expect(csvCell('say "hi"'), '"say ""hi"""');
    expect(csvCell('=SUM(A1)'), "'=SUM(A1)");
    expect(csvCell('-120.00'), '-120.00');
  });
}
