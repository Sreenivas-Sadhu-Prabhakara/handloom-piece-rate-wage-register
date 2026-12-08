/// CSV exports: the weaver roll (with IDs, for a welfare-scheme enrolment
/// drive or a society's records) and every line in the register.
library;

import 'register.dart';
import 'wages.dart';
import 'money.dart';

/// RFC 4180 quoting, plus a leading `'` on cells a spreadsheet would run as a
/// formula.
String csvCell(String v) {
  var s = v;
  if (s.isNotEmpty && '=+-@'.contains(s[0]) && double.tryParse(s) == null) {
    s = "'$s";
  }
  if (s.contains(RegExp(r'[",\r\n]'))) s = '"${s.replaceAll('"', '""')}"';
  return s;
}

String _csv(List<List<String>> rows) =>
    '${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';

/// One row per weaver: identity, and where they stand today.
String weaverRollCsv(Register r) {
  final rows = <List<String>>[
    [
      'name',
      'village',
      'phone',
      'e_shram_uan',
      'pehchan_id',
      'total_paid_inr',
      'due_now_inr',
      'advance_owed_inr',
      'yarn_with_weaver_kg',
    ],
  ];
  for (final w in r.weavers) {
    final s = settle(r, w.id);
    final yarn = r.yarnBalanceGrams(w.id);
    rows.add([
      w.name,
      w.village,
      w.phone,
      w.eShramUan,
      w.pehchanId,
      paiseToDecimal(r.totalPaid(w.id)),
      paiseToDecimal(s.netPaise),
      paiseToDecimal(s.advanceOutstandingPaise),
      formatKg(yarn).replaceAll(' kg', ''),
    ]);
  }
  return _csv(rows);
}

/// Every line, in the order written. Amount columns are in rupees with two
/// decimals; a column is blank where it does not apply.
String registerLinesCsv(Register r) {
  final rows = <List<String>>[
    [
      'date',
      'weaver',
      'type',
      'design_or_yarn',
      'quantity',
      'unit',
      'rate_inr',
      'yarn_kg',
      'wage_inr',
      'deduction_inr',
      'advance_inr',
      'recovered_inr',
      'net_paid_inr',
      'slip_no',
      'note',
    ],
  ];
  for (final e in r.entries) {
    final name = r.weaverById(e.weaverId)?.name ?? '';
    final row = List<String>.filled(15, '');
    row[0] = e.date;
    row[1] = name;
    row[14] = e.note;
    switch (e) {
      case YarnMovement():
        row[2] = e.isReturn ? 'yarn_return' : 'yarn_issue';
        row[3] = e.yarn;
        row[7] = formatKg(
          e.isReturn ? -e.grams : e.grams,
        ).replaceAll(' kg', '');
      case PieceReceipt():
        row[2] = 'receipt';
        row[3] = e.productName;
        row[4] = formatQuantity(e.quantityCenti);
        row[5] = e.unit.singular;
        row[6] = paiseToDecimal(e.ratePaise);
        row[8] = paiseToDecimal(e.wagePaise);
        row[9] = paiseToDecimal(e.deductionPaise);
      case Advance():
        row[2] = 'advance';
        row[10] = paiseToDecimal(e.amountPaise);
      case Payment():
        row[2] = 'payment';
        row[3] = e.mode.label;
        row[8] = paiseToDecimal(e.grossPaise);
        row[9] = paiseToDecimal(e.deductionPaise);
        row[11] = paiseToDecimal(e.recoveryPaise);
        row[12] = paiseToDecimal(e.netPaise);
        row[13] = '${e.slipNo}';
    }
    rows.add(row);
  }
  return _csv(rows);
}
