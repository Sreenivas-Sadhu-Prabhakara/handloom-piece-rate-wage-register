/// Rupees, quantities and yarn weights, all held as integers.
///
/// * Money is **paise** in an `int` — never a `double`, so adding up a month of
///   piece wages can never drift by a fraction of a paisa.
/// * Quantities (sarees, metres) are **hundredths of a unit**: `2` sarees is
///   `200`, `12.25` metres is `1225`.
/// * Yarn is whole **grams**.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// The largest single amount the register accepts: ₹10,00,00,000.00.
///
/// Bigger than any wage line a handloom unit writes, and small enough that a
/// rate multiplied by a quantity still fits comfortably in an `int`.
const int maxAmountPaise = 10000000000;

/// The largest quantity on one receipt line: 1,00,000 units, in hundredths.
const int maxQuantityCenti = 10000000;

/// The largest yarn weight on one line: 10 tonnes, in grams.
const int maxYarnGrams = 10000000;

/// Groups [digits] the Indian way: last three, then twos — `12,34,567`.
String groupIndian(String digits) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// `₹1,25,050.50`. Always two decimals: this is a wage register, and a slip
/// that drops the paise invites the question of where they went.
String formatRupees(int paise, {bool symbol = true}) {
  final negative = paise < 0;
  final abs = negative ? -paise : paise;
  final rupees = groupIndian((abs ~/ 100).toString());
  final frac = (abs % 100).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}${symbol ? '₹' : ''}$rupees.$frac';
}

/// `1250.50` — no symbol, no grouping, for CSV cells and edit fields.
String paiseToDecimal(int paise) {
  final negative = paise < 0;
  final abs = negative ? -paise : paise;
  return '${negative ? '-' : ''}${abs ~/ 100}.'
      '${(abs % 100).toString().padLeft(2, '0')}';
}

/// Reads a non-negative decimal with at most [places] decimals and returns it
/// scaled by 10^[places], or `null` if it is not such a number or exceeds
/// [max]. A longer fraction is rejected, never silently rounded.
int? parseScaled(String raw, int places, int max) {
  var s = raw.trim().replaceAll(',', '');
  if (s.startsWith('₹')) s = s.substring(1).trim();
  if (s.toLowerCase().startsWith('rs')) {
    s = s.substring(2).replaceFirst(RegExp(r'^\.?\s*'), '');
  }
  if (s.endsWith('/-')) s = s.substring(0, s.length - 2);
  final m = RegExp(r'^(\d{1,12})(?:\.(\d+))?$').firstMatch(s);
  if (m == null) return null;
  final fracText = m.group(2) ?? '';
  if (fracText.length > places) return null;
  var scale = 1;
  for (var i = 0; i < places; i++) {
    scale *= 10;
  }
  final whole = int.parse(m.group(1)!);
  if (whole > max ~/ scale) return null;
  final value =
      whole * scale +
      (fracText.isEmpty ? 0 : int.parse(fracText.padRight(places, '0')));
  return value > max ? null : value;
}

/// `1,250.50` / `₹1250` / `Rs. 1250/-` → paise.
int? parseRupees(String raw) => parseScaled(raw, 2, maxAmountPaise);

/// `2` / `12.25` → hundredths of a unit.
int? parseQuantity(String raw) => parseScaled(raw, 2, maxQuantityCenti);

/// Kilograms with up to three decimals (`1.250`) → grams.
int? parseKg(String raw) => parseScaled(raw, 3, maxYarnGrams);

/// `2` for 200, `12.25` for 1225, `0.5` for 50.
String formatQuantity(int centi) {
  final whole = centi ~/ 100;
  final frac = centi % 100;
  if (frac == 0) return '$whole';
  final f = frac.toString().padLeft(2, '0');
  return '$whole.${f.endsWith('0') ? f.substring(0, 1) : f}';
}

/// Grams as kilograms with three decimals: `1.250 kg`. Negative stays signed.
String formatKg(int grams) {
  final negative = grams < 0;
  final abs = negative ? -grams : grams;
  return '${negative ? '-' : ''}${abs ~/ 1000}.'
      '${(abs % 1000).toString().padLeft(3, '0')} kg';
}

/// `value × centi / 100`, rounded half-up to the nearest integer.
///
/// Used for rate × quantity (paise × hundredths → paise) and yarn norm ×
/// quantity (grams × hundredths → grams). Both inputs are non-negative.
int scaleByCenti(int value, int centi) {
  assert(value >= 0 && centi >= 0);
  return (value * centi + 50) ~/ 100;
}

const List<String> _ones = <String>[
  '', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine',
  'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen',
  'seventeen', 'eighteen', 'nineteen', //
];

const List<String> _tens = <String>[
  '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty',
  'ninety', //
];

String _below100(int n) {
  if (n < 20) return _ones[n];
  final t = _tens[n ~/ 10];
  return n % 10 == 0 ? t : '$t-${_ones[n % 10]}';
}

String _below1000(int n) {
  final h = n ~/ 100;
  final r = n % 100;
  final parts = <String>[
    if (h > 0) '${_ones[h]} hundred',
    if (r > 0) _below100(r),
  ];
  return parts.join(' ');
}

/// Whole rupees in words on the Indian scale: `12,34,567` →
/// `twelve lakh thirty-four thousand five hundred sixty-seven`.
String _rupeeWords(int n) {
  if (n == 0) return 'zero';
  final parts = <String>[];
  final crore = n ~/ 10000000;
  n %= 10000000;
  final lakh = n ~/ 100000;
  n %= 100000;
  final thousand = n ~/ 1000;
  n %= 1000;
  if (crore > 0) parts.add('${_rupeeWords(crore)} crore');
  if (lakh > 0) parts.add('${_below100(lakh)} lakh');
  if (thousand > 0) parts.add('${_below100(thousand)} thousand');
  if (n > 0) parts.add(_below1000(n));
  return parts.join(' ');
}

/// The amount line written on a slip: `Rupees two thousand five hundred and
/// fifty paise only`.
String rupeesInWords(int paise) {
  assert(paise >= 0);
  final rupees = paise ~/ 100;
  final p = paise % 100;
  final words = StringBuffer('Rupees ${_rupeeWords(rupees)}');
  if (p > 0) words.write(' and ${_below100(p)} paise');
  words.write(' only');
  final s = words.toString();
  return s[0].toUpperCase() + s.substring(1);
}
