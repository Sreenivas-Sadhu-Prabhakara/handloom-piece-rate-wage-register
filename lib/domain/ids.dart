/// Identity numbers a weaver may carry, and how the register checks them.
///
/// * **e-Shram UAN** — the 12-digit Universal Account Number on the e-Shram
///   card issued to unorganised workers by the Ministry of Labour and
///   Employment. Checked for shape only (12 digits); the app cannot and does
///   not verify it against the e-Shram portal.
/// * **Pehchan card** — the identity card issued to handloom weavers through
///   the Office of the Development Commissioner (Handlooms). Its number format
///   is not checked beyond a length and character limit, because the register
///   should accept whatever is printed on the card.
library;

/// Strips spaces and dashes a person types between digit groups.
String normaliseDigits(String raw) => raw.replaceAll(RegExp(r'[\s-]'), '');

/// `null` when [raw] is empty (the ID is optional) or a valid 12-digit UAN;
/// otherwise a sentence saying what is wrong.
String? eShramError(String raw) {
  final s = normaliseDigits(raw);
  if (s.isEmpty) return null;
  if (!RegExp(r'^\d+$').hasMatch(s)) return 'e-Shram UAN is digits only';
  if (s.length != 12) return 'e-Shram UAN has 12 digits (this has ${s.length})';
  return null;
}

/// `null` when [raw] is empty or looks like a card number; otherwise why not.
String? pehchanError(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  if (s.length > 30) return 'Pehchan ID is longer than 30 characters';
  if (!RegExp(r'^[A-Za-z0-9/\- ]+$').hasMatch(s)) {
    return 'Pehchan ID may hold letters, digits, spaces, / and - only';
  }
  return null;
}

/// `XXXX XXXX 1234` — a slip handed to a weaver or pinned on a wall should not
/// carry the full number.
String maskUan(String uan) {
  final s = normaliseDigits(uan);
  if (s.length < 4) return s;
  return 'XXXX XXXX ${s.substring(s.length - 4)}';
}

/// `1234 5678 9012` — the full number, grouped for reading.
String groupUan(String uan) {
  final s = normaliseDigits(uan);
  if (s.length != 12) return s;
  return '${s.substring(0, 4)} ${s.substring(4, 8)} ${s.substring(8)}';
}
