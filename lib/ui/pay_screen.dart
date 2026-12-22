import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/register.dart';
import '../domain/wages.dart';
import 'app_scope.dart';
import 'common.dart';
import 'slip_screen.dart';

/// Shows exactly what will be paid, lets the user lower the advance
/// recovery, and writes the payment only on the button press.
class PayScreen extends StatefulWidget {
  const PayScreen({required this.weaverId, super.key});
  final String weaverId;

  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  TextEditingController? _recovery;
  final _note = TextEditingController();
  String _date = isoDate(DateTime.now());
  PaymentMode _mode = PaymentMode.cash;
  bool _busy = false;

  @override
  void dispose() {
    _recovery?.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final r = store.register;
    final full = settle(r, widget.weaverId);
    final recoveryField = _recovery ??= TextEditingController(
      text: paiseToDecimal(full.maxRecoveryPaise),
    );
    final asked = recoveryField.text.trim().isEmpty
        ? 0
        : parseRupees(recoveryField.text);
    Settlement? s;
    String? recoveryError;
    if (asked == null) {
      recoveryError = 'Write it like 500 or 500.50';
    } else {
      try {
        s = settle(r, widget.weaverId, recoveryPaise: asked);
      } on RegisterException catch (e) {
        recoveryError = e.message;
      }
    }
    final shown = s ?? full;
    final check = checkSettlement(shown, r.settings.minDailyWagePaise);
    final scheme = Theme.of(context).colorScheme;

    return FormPage(
      title: 'Pay ${r.weaverById(widget.weaverId)?.name ?? ''}',
      saveLabel: s == null ? 'Pay' : 'Pay ${formatRupees(s.netPaise)}',
      onSave: s == null || s.isEmpty || _busy
          ? null
          : () async {
              setState(() => _busy = true);
              try {
                final p = await store.pay(
                  s!,
                  date: _date,
                  mode: _mode,
                  note: _note.text.trim(),
                );
                if (!context.mounted) return;
                await Navigator.pushReplacement(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => SlipScreen(paymentId: p.id),
                  ),
                );
              } on RegisterException catch (e) {
                if (context.mounted) showMessage(context, e.message);
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final rc in shown.receipts)
                  FigureRow(
                    '${rc.date} · ${formatQuantity(rc.quantityCenti)} '
                    '${rc.unit.plural} ${rc.productName}',
                    formatRupees(rc.earnedPaise),
                  ),
                const Divider(),
                FigureRow('Gross wages', formatRupees(shown.grossPaise)),
                if (shown.deductionPaise > 0)
                  FigureRow(
                    'Quality deductions',
                    '-${formatRupees(shown.deductionPaise)}',
                  ),
                FigureRow(
                  'Advance recovered',
                  '-${formatRupees(shown.recoveryPaise)}',
                ),
                FigureRow(
                  'Net to pay',
                  formatRupees(shown.netPaise),
                  bold: true,
                ),
                FigureRow(
                  'Advance still owed after',
                  formatRupees(shown.advanceAfterPaise),
                ),
              ],
            ),
          ),
        ),
        if (full.deductionOverCapPaise > 0)
          DeductionOverCapWarning(
            overPaise: full.deductionOverCapPaise,
            capPercent: r.settings.maxRecoveryPercent,
          ),
        if (HighCapNotice.isNeeded(r.settings))
          HighCapNotice(
            onUseLegal: () {
              if (!mounted) return;
              setState(
                () => recoveryField.text = paiseToDecimal(
                  settle(store.register, widget.weaverId).maxRecoveryPaise,
                ),
              );
            },
          ),
        if (full.advanceOutstandingPaise > 0)
          TextField(
            controller: recoveryField,
            decoration: InputDecoration(
              labelText: 'Advance to recover now, ₹',
              helperText:
                  'At most ${formatRupees(full.maxRecoveryPaise)}. Deductions '
                  'and advance together stay within '
                  '${r.settings.maxRecoveryPercent}% of gross wages (set in '
                  'settings).',
              helperMaxLines: 4,
              errorText: recoveryError,
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
          ),
        DateField(value: _date, onChanged: (v) => setState(() => _date = v)),
        SegmentedButton<PaymentMode>(
          segments: [
            for (final m in PaymentMode.values)
              ButtonSegment(value: m, label: Text(m.label)),
          ],
          selected: {_mode},
          onSelectionChanged: (v) => setState(() => _mode = v.first),
        ),
        TextField(
          controller: _note,
          decoration: const InputDecoration(
            labelText: 'Note on slip (optional)',
          ),
        ),
        if (check == WageCheck.below)
          Text(
            'Spread over the standard loom days of these lots, this comes to '
            '${formatRupees(shown.effectiveDailyPaise ?? 0)} a day — below the '
            'daily minimum wage of '
            '${formatRupees(r.settings.minDailyWagePaise)} entered in settings.',
            style: TextStyle(color: scheme.error),
          ),
        if (check == WageCheck.meets)
          Text(
            'About ${formatRupees(shown.effectiveDailyPaise ?? 0)} per standard '
            'loom day — at or above the daily minimum entered in settings.',
          ),
        const Text(
          'Nothing is written until you press Pay. A payment cannot '
          'be deleted afterwards.',
        ),
      ],
    );
  }
}
