/// The payment slip: plain monospaced text, so it prints the same on a thermal
/// printer, in a WhatsApp message or on an A4 sheet.
library;

import 'ids.dart';
import 'money.dart';
import 'register.dart';
import 'wages.dart';

/// Characters per line. Fits a 58 mm thermal roll in its small font and reads
/// fine anywhere wider.
const int slipWidth = 42;

String _rule([String c = '-']) => c * slipWidth;

/// `label ........ value`, right-aligned to [slipWidth].
String _pair(String label, String value) {
  final gap = slipWidth - label.length - value.length;
  return gap >= 1
      ? '$label${' ' * gap}$value'
      : '$label\n${value.padLeft(slipWidth)}';
}

/// Yarn with the weaver just after [p] was written — so a reprinted slip shows
/// the figure it showed on the day.
int _yarnAt(Register r, Payment p) {
  final at = r.entries.indexWhere((e) => e.id == p.id);
  final upTo = r.copyWith(entries: r.entries.sublist(0, at + 1));
  return upTo.yarnBalanceGrams(p.weaverId);
}

/// The slip for payment [p], exactly as recorded.
String buildSlip(Register r, Payment p) {
  final w = r.weaverById(p.weaverId);
  final s = settlementOf(r, p);
  final out = <String>[];
  final unit = r.settings.unitName.trim();

  out.add(
    'PIECE-RATE WAGE SLIP'.padRight(slipWidth - 10) +
        'No. ${p.slipNo.toString().padLeft(6, '0')}'.padLeft(10),
  );
  if (unit.isNotEmpty) out.add(unit);
  out.add(_pair('Date', p.date));
  out.add(_rule());
  out.add('Weaver: ${w?.name ?? '(removed)'}');
  if (w != null && w.village.isNotEmpty) out.add('Village: ${w.village}');
  if (w != null && w.eShramUan.isNotEmpty) {
    out.add('e-Shram UAN: ${maskUan(w.eShramUan)}');
  }
  if (w != null && w.pehchanId.isNotEmpty) {
    out.add('Pehchan ID: ${w.pehchanId}');
  }
  out.add(_rule());

  if (s.receipts.isEmpty) {
    out.add('No pieces settled on this slip.');
  }
  for (final rc in s.receipts) {
    out.add('${rc.date}  ${rc.productName}');
    out.add(
      _pair(
        '  ${formatQuantity(rc.quantityCenti)} '
        '${rc.quantityCenti == 100 ? rc.unit.singular : rc.unit.plural}'
        ' x ${formatRupees(rc.ratePaise)}',
        formatRupees(rc.wagePaise),
      ),
    );
    if (rc.deductionPaise > 0) {
      final why = rc.note.isEmpty ? 'deduction' : rc.note;
      out.add(_pair('  less: $why', '-${formatRupees(rc.deductionPaise)}'));
    }
  }
  out.add(_rule());
  out.add(_pair('Gross wages', formatRupees(p.grossPaise)));
  if (p.deductionPaise > 0) {
    out.add(_pair('Quality deductions', '-${formatRupees(p.deductionPaise)}'));
  }
  if (p.recoveryPaise > 0) {
    out.add(_pair('Advance recovered', '-${formatRupees(p.recoveryPaise)}'));
  }
  out.add(_rule('='));
  out.add(_pair('NET PAID (${p.mode.label})', formatRupees(p.netPaise)));
  out.add(rupeesInWords(p.netPaise));
  out.add(_rule('='));
  out.add(_pair('Advance before', formatRupees(s.advanceOutstandingPaise)));
  out.add(_pair('Advance still owed', formatRupees(s.advanceAfterPaise)));
  final yarn = _yarnAt(r, p);
  if (yarn != 0) out.add(_pair('Yarn with weaver', formatKg(yarn)));
  if (p.note.isNotEmpty) out.add('Note: ${p.note}');
  out.add('');
  out.add('Received by: ____________');
  out.add('Paid by:     ____________');
  return out.join('\n');
}
