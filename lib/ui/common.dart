import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/money.dart';
import '../domain/register.dart';
import 'app_scope.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Copies [text] and says so.
Future<void> copyText(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showMessage(context, '$what copied');
}

/// Hands [text] to the system share sheet — the user picks the app (a
/// printer app, WhatsApp, email). This app sends nothing itself.
Future<void> shareText(
  BuildContext context,
  String text,
  String subject,
) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  } on Exception {
    if (context.mounted) {
      await copyText(context, text, 'Sharing is not available here, so it was');
    }
  }
}

/// A date the user can change, held as `yyyy-mm-dd`.
class DateField extends StatelessWidget {
  const DateField({required this.value, required this.onChanged, super.key});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(labelText: 'Date'),
      child: Row(
        children: [
          Expanded(child: Text(value)),
          TextButton(
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.tryParse(value) ?? now,
                firstDate: DateTime(now.year - 5),
                lastDate: DateTime(now.year + 1),
              );
              if (picked != null) onChanged(isoDate(picked));
            },
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }
}

/// The page every entry form sits in: fields, then one Save button that is
/// live only when [onSave] is set.
class FormPage extends StatelessWidget {
  const FormPage({
    required this.title,
    required this.children,
    required this.onSave,
    this.saveLabel = 'Save',
    super.key,
  });

  final String title;
  final List<Widget> children;

  /// Null while the form cannot be saved.
  final VoidCallback? onSave;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      // Save sits below the scroll, so it is never hidden under a long form.
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final c in children)
            Padding(padding: const EdgeInsets.only(bottom: 14), child: c),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: onSave, child: Text(saveLabel)),
        ),
      ),
    );
  }
}

/// Shown when quality deductions alone pass the legal limit. The app does not lower
/// them itself: which lot to change is the user's decision.
class DeductionOverCapWarning extends StatelessWidget {
  const DeductionOverCapWarning({required this.overPaise, super.key});

  final int overPaise;

  @override
  Widget build(BuildContext context) => Text(
    'Quality deductions alone are ${formatRupees(overPaise)} over the '
    '$legalDeductionCapPercent% limit on gross wages. For an employee, that '
    'part must wait '
    'for a later payment ($legalDeductionCapSource). Before paying: delete the '
    'lot and receive it again with a deduction ${formatRupees(overPaise)} '
    'lower (spread it if there are several). The lot is then priced at the '
    'design’s rate today, so check that rate first. Then enter '
    '${formatRupees(overPaise)} as an advance, with the note “deduction '
    'carried forward”, so it is recovered later.',
    style: TextStyle(color: Theme.of(context).colorScheme.error),
  );
}

/// Shown while the saved limit is above the one for employees, with one
/// button to take the legal one. Nothing changes until it is pressed.
/// Callers show it only while [isNeeded].
class HighCapNotice extends StatelessWidget {
  const HighCapNotice({required this.onUseLegal, super.key});

  static bool isNeeded(Settings s) =>
      s.maxRecoveryPercent > legalDeductionCapPercent;

  /// Called after the new limit is stored, when this notice may be gone.
  final VoidCallback onUseLegal;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final saved = store.register.settings.maxRecoveryPercent;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your saved limit is $saved%. For an employee, deductions and '
              'advance together may take at most $legalDeductionCapPercent% of '
              'the wages in one payment ($legalDeductionCapSource). Keep '
              '$saved% only if your weavers are self-employed.',
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () async {
                await store.apply(
                  (r) => r.copyWith(
                    settings: r.settings.copyWith(
                      maxRecoveryPercent: legalDeductionCapPercent,
                    ),
                  ),
                );
                onUseLegal();
              },
              child: const Text('Use $legalDeductionCapPercent%'),
            ),
          ],
        ),
      ),
    );
  }
}

/// A label on the left, a figure on the right.
class FigureRow extends StatelessWidget {
  const FigureRow(
    this.label,
    this.value, {
    this.color,
    this.bold = false,
    super.key,
  });

  final String label;
  final String value;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(
      fontWeight: bold ? FontWeight.w700 : null,
      color: color,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
