import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/register.dart';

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
