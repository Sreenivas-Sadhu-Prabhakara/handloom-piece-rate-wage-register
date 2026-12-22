import 'package:flutter/material.dart';

import '../domain/export.dart';
import '../domain/money.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _settings = RegisterScope.read(context).register.settings;
  late final _unit = TextEditingController(text: _settings.unitName);
  late final _minWage = TextEditingController(
    text: _settings.minDailyWagePaise > 0
        ? paiseToDecimal(_settings.minDailyWagePaise)
        : '',
  );
  late final _cap = TextEditingController(
    text: '${_settings.maxRecoveryPercent}',
  );

  @override
  void dispose() {
    _unit.dispose();
    _minWage.dispose();
    _cap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final r = store.register;
    final minWage = _minWage.text.trim().isEmpty
        ? 0
        : parseRupees(_minWage.text);
    final cap = int.tryParse(_cap.text.trim());
    final capOk = cap != null && cap >= 0 && cap <= 100;
    final text = Theme.of(context).textTheme;
    void changed(String _) => setState(() {});

    return Scaffold(
      appBar: AppBar(title: const Text('Settings and export')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _unit,
            decoration: const InputDecoration(
              labelText: 'Your name / society / unit (printed on slips)',
            ),
            onChanged: changed,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _minWage,
            decoration: InputDecoration(
              labelText: 'Daily minimum wage, ₹ (check current rules)',
              helperText:
                  'Notified by your state for your category of work. Leave '
                  'blank to skip the check.',
              helperMaxLines: 3,
              errorText: minWage == null ? 'Write it like 450 or 450.50' : null,
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: changed,
          ),
          const SizedBox(height: 14),
          if (HighCapNotice.isNeeded(r.settings)) ...[
            HighCapNotice(
              onUseLegal: () {
                if (!mounted) return;
                setState(() => _cap.text = '$legalDeductionCapPercent');
              },
            ),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _cap,
            decoration: InputDecoration(
              labelText: 'Most of one payment that may recover advances, %',
              helperText:
                  'Counted on what was earned after quality deductions. For '
                  'employees the law also stops deductions and advance '
                  'together at $legalDeductionCapPercent% of gross wages '
                  '($legalDeductionCapSource). The app keeps to that unless '
                  'you enter more than $legalDeductionCapPercent; do so only '
                  'for self-employed weavers.',
              helperMaxLines: 9,
              errorText: capOk ? null : 'A whole number from 0 to 100',
            ),
            keyboardType: TextInputType.number,
            onChanged: changed,
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: minWage == null || !capOk
                ? null
                : () async {
                    await store.apply(
                      (r) => r.copyWith(
                        settings: r.settings.copyWith(
                          unitName: _unit.text.trim(),
                          minDailyWagePaise: minWage,
                          maxRecoveryPercent: cap,
                        ),
                      ),
                    );
                    if (context.mounted) showMessage(context, 'Settings saved');
                  },
            child: const Text('Save settings'),
          ),
          const SizedBox(height: 24),
          Text('Export', style: text.titleMedium),
          const Text(
            'The register lives only on this device. Export it regularly — '
            'it is your only backup.',
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () =>
                shareText(context, weaverRollCsv(r), 'Weaver roll (CSV)'),
            child: const Text('Weaver roll with IDs (CSV)'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () =>
                shareText(context, registerLinesCsv(r), 'Register lines (CSV)'),
            child: const Text('Every register line (CSV)'),
          ),
          const SizedBox(height: 24),
          Text('What this app does not do', style: text.titleMedium),
          const Text(
            'No account, no cloud, no sync, no network calls. It does not '
            'register anyone on e-Shram or any welfare scheme, does not check '
            'IDs online, does not know your state’s minimum wage, and is not '
            'a payroll, PF/ESI or tax tool.',
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () async {
              final yes = await confirm(
                context,
                title: 'Delete the whole register?',
                body:
                    'Every weaver, design and line on this device. There is '
                    'no other copy unless you exported one.',
                action: 'Delete everything',
              );
              if (yes) await store.deleteEverything();
              if (yes && context.mounted) Navigator.pop(context);
            },
            child: const Text('Delete everything on this device'),
          ),
        ],
      ),
    );
  }
}
