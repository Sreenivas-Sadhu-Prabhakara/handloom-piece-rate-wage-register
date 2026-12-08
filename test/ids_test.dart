import 'package:flutter_test/flutter_test.dart';
import 'package:handloom_wage_register/domain/ids.dart';

void main() {
  test('e-Shram UAN must be 12 digits when given', () {
    expect(eShramError(''), isNull);
    expect(eShramError('1234 5678 9012'), isNull);
    expect(eShramError('1234-5678-9012'), isNull);
    expect(eShramError('12345678901'), contains('12 digits'));
    expect(eShramError('1234567890AB'), contains('digits only'));
  });

  test('Pehchan ID is free-form but bounded', () {
    expect(pehchanError(''), isNull);
    expect(pehchanError('PH/2023-0042'), isNull);
    expect(pehchanError('x' * 31), isNotNull);
    expect(pehchanError('<script>'), isNotNull);
  });

  test('masking keeps only the last four digits', () {
    expect(maskUan('123456789012'), 'XXXX XXXX 9012');
    expect(groupUan('123456789012'), '1234 5678 9012');
  });
}
