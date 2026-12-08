import 'package:flutter/material.dart';

import '../domain/ids.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'common.dart';

/// Adds a weaver, or edits one when [existing] is given.
class WeaverForm extends StatefulWidget {
  const WeaverForm({this.existing, super.key});

  final Weaver? existing;

  @override
  State<WeaverForm> createState() => _WeaverFormState();
}

class _WeaverFormState extends State<WeaverForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _village = TextEditingController(text: widget.existing?.village);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _uan = TextEditingController(
    text: groupUan(widget.existing?.eShramUan ?? ''),
  );
  late final _pehchan = TextEditingController(text: widget.existing?.pehchanId);

  @override
  void dispose() {
    for (final c in [_name, _village, _phone, _uan, _pehchan]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final store = RegisterScope.read(context);
    final w = Weaver(
      id: widget.existing?.id ?? store.newId('w'),
      name: _name.text.trim(),
      village: _village.text.trim(),
      phone: _phone.text.trim(),
      eShramUan: normaliseDigits(_uan.text),
      pehchanId: _pehchan.text.trim(),
    );
    final error = await store.apply((r) => r.withWeaver(w));
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final uanError = eShramError(_uan.text);
    final pehchanErr = pehchanError(_pehchan.text);
    final ok =
        _name.text.trim().isNotEmpty && uanError == null && pehchanErr == null;
    void changed(String _) => setState(() {});
    return FormPage(
      title: widget.existing == null ? 'Add weaver' : 'Edit weaver',
      onSave: ok ? _save : null,
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Name'),
          textCapitalization: TextCapitalization.words,
          onChanged: changed,
        ),
        TextField(
          controller: _village,
          decoration: const InputDecoration(labelText: 'Village / area'),
          onChanged: changed,
        ),
        TextField(
          controller: _phone,
          decoration: const InputDecoration(labelText: 'Phone (optional)'),
          keyboardType: TextInputType.phone,
          onChanged: changed,
        ),
        TextField(
          controller: _uan,
          decoration: InputDecoration(
            labelText: 'e-Shram UAN (12 digits, optional)',
            errorText: uanError,
          ),
          keyboardType: TextInputType.number,
          onChanged: changed,
        ),
        TextField(
          controller: _pehchan,
          decoration: InputDecoration(
            labelText: 'Pehchan weaver ID (optional)',
            errorText: pehchanErr,
          ),
          onChanged: changed,
        ),
        const Text(
          'IDs are checked for shape only. The app does not look anything up '
          'on the e-Shram portal or any other site.',
        ),
      ],
    );
  }
}
