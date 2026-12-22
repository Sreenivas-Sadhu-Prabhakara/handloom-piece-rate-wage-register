import 'package:flutter/material.dart';

import '../domain/ids.dart';
import '../domain/money.dart';
import '../domain/register.dart';
import '../domain/wages.dart';
import 'app_scope.dart';
import 'common.dart';
import 'entry_forms.dart';
import 'pay_screen.dart';
import 'slip_screen.dart';
import 'theme.dart';
import 'weaver_form.dart';

class WeaverScreen extends StatelessWidget {
  const WeaverScreen({required this.weaverId, super.key});

  final String weaverId;

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final r = store.register;
    final w = r.weaverById(weaverId);
    if (w == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This weaver was removed.')),
      );
    }
    final s = settle(r, w.id);
    final yarn = r.yarnBalanceGrams(w.id);
    final scheme = Theme.of(context).colorScheme;
    final lines = r.entriesFor(w.id).reversed.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(w.name),
        actions: [
          IconButton(
            tooltip: 'Edit weaver',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _open(context, WeaverForm(existing: w)),
          ),
          if (lines.isEmpty)
            IconButton(
              tooltip: 'Remove weaver',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final yes = await confirm(
                  context,
                  title: 'Remove ${w.name}?',
                  body: 'They have no lines in the register yet.',
                  action: 'Remove',
                );
                if (!yes || !context.mounted) return;
                await store.apply((r) => r.withoutWeaver(w.id));
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (w.village.isNotEmpty ||
              w.eShramUan.isNotEmpty ||
              w.pehchanId.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                [
                  if (w.village.isNotEmpty) w.village,
                  if (w.eShramUan.isNotEmpty)
                    'e-Shram ${groupUan(w.eShramUan)}',
                  if (w.pehchanId.isNotEmpty) 'Pehchan ${w.pehchanId}',
                ].join(' · '),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  FigureRow(
                    'Wages for unpaid lots',
                    formatRupees(s.grossPaise),
                  ),
                  if (s.deductionPaise > 0)
                    FigureRow(
                      'Quality deductions',
                      '-${formatRupees(s.deductionPaise)}',
                    ),
                  FigureRow(
                    'Advance owed',
                    formatRupees(s.advanceOutstandingPaise),
                  ),
                  if (s.recoveryPaise > 0)
                    FigureRow(
                      'Recovery on next payment',
                      '-${formatRupees(s.recoveryPaise)}',
                    ),
                  const Divider(),
                  FigureRow(
                    'Payable now',
                    formatRupees(s.netPaise),
                    bold: true,
                    color: AppTheme.dueColor(s.netPaise, scheme),
                  ),
                  FigureRow('Yarn with weaver', formatKg(yarn)),
                ],
              ),
            ),
          ),
          if (s.deductionOverCapPaise > 0)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: DeductionOverCapWarning(
                overPaise: s.deductionOverCapPaise,
                capPercent: r.settings.maxRecoveryPercent,
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _open(context, YarnForm(weaverId: w.id)),
                icon: const Icon(Icons.call_made),
                label: const Text('Issue yarn'),
              ),
              OutlinedButton.icon(
                onPressed: () => _open(context, ReceiptForm(weaverId: w.id)),
                icon: const Icon(Icons.call_received),
                label: const Text('Receive pieces'),
              ),
              OutlinedButton.icon(
                onPressed: () => _open(context, AdvanceForm(weaverId: w.id)),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Give advance'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: s.isEmpty
                ? null
                : () => _open(context, PayScreen(weaverId: w.id)),
            icon: const Icon(Icons.receipt_long),
            label: Text(
              s.isEmpty ? 'Nothing to pay yet' : 'Pay and print slip',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Register lines',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (lines.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Nothing written for this weaver yet.'),
            ),
          for (final e in lines) _EntryTile(entry: e, locked: r.isLocked(e)),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.locked});

  final Entry entry;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String title, String amount) = switch (entry) {
      YarnMovement(:final grams, :final yarn, :final isReturn) => (
        isReturn ? Icons.call_received : Icons.call_made,
        '${isReturn ? 'Yarn returned' : 'Yarn issued'}${yarn.isEmpty ? '' : ' · $yarn'}',
        formatKg(grams),
      ),
      PieceReceipt e => (
        Icons.inventory_2_outlined,
        '${formatQuantity(e.quantityCenti)} ${e.unit.plural} · ${e.productName}',
        formatRupees(e.earnedPaise),
      ),
      Advance(:final amountPaise) => (
        Icons.payments_outlined,
        'Advance given',
        formatRupees(amountPaise),
      ),
      Payment e => (
        Icons.receipt_long,
        'Paid · slip ${e.slipNo} · ${e.mode.label}',
        formatRupees(e.netPaise),
      ),
    };
    final store = RegisterScope.read(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(
        [entry.date, if (entry.note.isNotEmpty) entry.note].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(amount),
          if (!locked)
            IconButton(
              tooltip: 'Delete line',
              icon: const Icon(Icons.close),
              onPressed: () async {
                final yes = await confirm(
                  context,
                  title: 'Delete this line?',
                  body: '$title, ${entry.date}',
                  action: 'Delete',
                );
                if (!yes) return;
                final error = await store.apply(
                  (r) => r.withoutEntry(entry.id),
                );
                if (error != null && context.mounted) {
                  showMessage(context, error);
                }
              },
            ),
        ],
      ),
      onTap: entry is Payment
          ? () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SlipScreen(paymentId: entry.id),
              ),
            )
          : null,
    );
  }
}
