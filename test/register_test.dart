import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:handloom_wage_register/domain/register.dart';

import 'fixtures.dart';

void main() {
  test('yarn balance = issued − returned − norm × pieces received', () {
    var r = workedExample();
    // 2000 g − 2 × 450 g − 12.25 m × 80 g = 120 g still with Lakshmi.
    expect(r.yarnBalanceGrams('w1'), 120);
    r = r.withEntry(
      const YarnMovement(
        id: 'y2',
        weaverId: 'w1',
        date: '2026-12-06',
        grams: 100,
        isReturn: true,
      ),
    );
    expect(r.yarnBalanceGrams('w1'), 20);
  });

  test('a rate change does not touch lots already received', () {
    final r = workedExample().withProduct(
      const Product(
        id: 'p1',
        name: 'Silk saree',
        unit: PayUnit.piece,
        ratePaise: 200000,
      ),
    );
    final lot = r.entryById('rc1')! as PieceReceipt;
    expect(lot.ratePaise, 180000);
    expect(lot.wagePaise, 360000);
    expect(lot.earnedPaise, 350000);
  });

  group('refuses lines that do not make sense', () {
    final r = workedExample();
    test('fractional pieces', () {
      expect(
        () => r.withEntry(receiptOf(saree, 150, id: 'x')),
        throwsA(isA<RegisterException>()),
      );
    });
    test('fractional metres are fine', () {
      expect(r.withEntry(receiptOf(cotton, 150, id: 'x')).entries.length, 5);
    });
    test('a deduction larger than the wage', () {
      expect(
        () =>
            r.withEntry(receiptOf(saree, 100, id: 'x', deductionPaise: 180001)),
        throwsA(isA<RegisterException>()),
      );
    });
    test('a zero advance, zero yarn, unknown weaver, bad date', () {
      expect(
        () => r.withEntry(
          const Advance(
            id: 'x',
            weaverId: 'w1',
            date: '2026-12-01',
            amountPaise: 0,
          ),
        ),
        throwsA(isA<RegisterException>()),
      );
      expect(
        () => r.withEntry(
          const YarnMovement(
            id: 'x',
            weaverId: 'w1',
            date: '2026-12-01',
            grams: 0,
          ),
        ),
        throwsA(isA<RegisterException>()),
      );
      expect(
        () => r.withEntry(
          const Advance(
            id: 'x',
            weaverId: 'nobody',
            date: '2026-12-01',
            amountPaise: 1,
          ),
        ),
        throwsA(isA<RegisterException>()),
      );
      expect(
        () => r.withEntry(
          const Advance(
            id: 'x',
            weaverId: 'w1',
            date: '2026-02-30',
            amountPaise: 1,
          ),
        ),
        throwsA(isA<RegisterException>()),
      );
    });
    test('a duplicate e-Shram UAN', () {
      expect(
        () => r.withWeaver(
          const Weaver(id: 'w2', name: 'Ravi', eShramUan: '123456789012'),
        ),
        throwsA(isA<RegisterException>()),
      );
    });
    test('removing a weaver with history', () {
      expect(() => r.withoutWeaver('w1'), throwsA(isA<RegisterException>()));
    });
  });

  test('survives a JSON round trip unchanged', () {
    final r = workedExample();
    final text = jsonEncode(r.toJson());
    final back = Register.fromJson(jsonDecode(text));
    expect(jsonEncode(back.toJson()), text);
    expect(back.entries.whereType<PieceReceipt>().first.deductionPaise, 10000);
  });

  test('rejects a corrupt document instead of half-loading it', () {
    expect(
      () => Register.fromJson({
        'entries': [
          {'type': 'mystery', 'id': 'x', 'weaverId': 'w', 'date': '2026-01-01'},
        ],
      }),
      throwsFormatException,
    );
    expect(() => Register.fromJson([1, 2]), throwsFormatException);
    expect(
      () => Register.fromJson({
        'weavers': [
          {'id': 'w', 'name': 'A'},
        ],
        'entries': [
          {
            'type': 'advance',
            'id': 'x',
            'weaverId': 'w',
            'date': '2026-01-01',
            'amountPaise': 1.5,
          },
        ],
      }),
      throwsFormatException,
    );
  });
}
