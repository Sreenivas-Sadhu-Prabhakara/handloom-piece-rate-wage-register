import 'package:flutter_test/flutter_test.dart';
import 'package:handloom_wage_register/domain/money.dart';

void main() {
  group('formatRupees', () {
    for (final (paise, text) in [
      (0, '₹0.00'),
      (5, '₹0.05'),
      (180000, '₹1,800.00'),
      (12345678, '₹1,23,456.78'),
      (1000000000, '₹1,00,00,000.00'),
      (-10000, '-₹100.00'),
    ]) {
      test('$paise → $text', () => expect(formatRupees(paise), text));
    }
  });

  group('parseRupees', () {
    for (final (raw, paise) in [
      ('1800', 180000),
      ('1,800', 180000),
      ('₹1,800.5', 180050),
      ('Rs. 45.50', 4550),
      ('200/-', 20000),
      ('0.05', 5),
    ]) {
      test('"$raw" → $paise', () => expect(parseRupees(raw), paise));
    }
    for (final raw in ['', 'abc', '1.234', '-5', '1.2.3', '100000000000']) {
      test('"$raw" is refused', () => expect(parseRupees(raw), isNull));
    }
  });

  test('quantities and yarn weights', () {
    expect(parseQuantity('12.25'), 1225);
    expect(parseQuantity('2'), 200);
    expect(parseQuantity('1.255'), isNull);
    expect(parseKg('1.25'), 1250);
    expect(parseKg('0.080'), 80);
    expect(formatQuantity(1225), '12.25');
    expect(formatQuantity(1250), '12.5');
    expect(formatQuantity(200), '2');
    expect(formatKg(1250), '1.250 kg');
    expect(formatKg(-120), '-0.120 kg');
  });

  test('rate × quantity rounds half-up to the paisa', () {
    // ₹45.50 × 12.25 m = ₹557.375 → ₹557.38
    expect(scaleByCenti(4550, 1225), 55738);
    // ₹45.50 × 12.24 m = ₹556.92 exactly
    expect(scaleByCenti(4550, 1224), 55692);
    expect(scaleByCenti(180000, 200), 360000);
    expect(scaleByCenti(0, 500), 0);
  });

  group('rupeesInWords', () {
    for (final (paise, words) in [
      (0, 'Rupees zero only'),
      (205738, 'Rupees two thousand fifty-seven and thirty-eight paise only'),
      (
        12345600,
        'Rupees one lakh twenty-three thousand four hundred fifty-six only',
      ),
      (1000000000, 'Rupees one crore only'),
      (11, 'Rupees zero and eleven paise only'),
    ]) {
      test('$paise', () => expect(rupeesInWords(paise), words));
    }
  });
}
