import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/register.dart';
import '../domain/wages.dart';
import 'app_scope.dart';
import 'common.dart';

/// Writes [entry] and closes the form, or says why it was refused.
Future<void> _write(BuildContext context, Entry entry) async {
  final error = await RegisterScope.read(
    context,
  ).apply((r) => r.withEntry(entry));
  if (!context.mounted) return;
  if (error != null) return showMessage(context, error);
  Navigator.pop(context);
}

class YarnForm extends StatefulWidget {
  const YarnForm({required this.weaverId, super.key});
  final String weaverId;

  @override
  State<YarnForm> createState() => _YarnFormState();
}

class _YarnFormState extends State<YarnForm> {
  final _kg = TextEditingController();
  final _yarn = TextEditingController();
  final _note = TextEditingController();
  String _date = isoDate(DateTime.now());
  bool _isReturn = false;

  @override
  void dispose() {
    _kg.dispose();
    _yarn.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grams = parseKg(_kg.text);
    final valid = grams != null && grams > 0;
    return FormPage(
      title: _isReturn ? 'Yarn returned' : 'Issue yarn',
      onSave: valid
          ? () => _write(
              context,
              YarnMovement(
                id: RegisterScope.read(context).newId('y'),
                weaverId: widget.weaverId,
                date: _date,
                grams: grams,
                yarn: _yarn.text.trim(),
                isReturn: _isReturn,
                note: _note.text.trim(),
              ),
            )
          : null,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Issued to weaver')),
            ButtonSegment(value: true, label: Text('Returned unused')),
          ],
          selected: {_isReturn},
          onSelectionChanged: (v) => setState(() => _isReturn = v.first),
        ),
        DateField(value: _date, onChanged: (v) => setState(() => _date = v)),
        TextField(
          controller: _kg,
          decoration: InputDecoration(
            labelText: 'Weight in kg (e.g. 1.250)',
            errorText: _kg.text.isEmpty || valid
                ? null
                : 'Up to 3 decimals, more than 0',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
        TextField(
          controller: _yarn,
          decoration: const InputDecoration(
            labelText: 'Yarn (e.g. silk warp 2/20-22 D, zari)',
          ),
        ),
        TextField(
          controller: _note,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
      ],
    );
  }
}

class ReceiptForm extends StatefulWidget {
  const ReceiptForm({required this.weaverId, super.key});
  final String weaverId;

  @override
  State<ReceiptForm> createState() => _ReceiptFormState();
}

class _ReceiptFormState extends State<ReceiptForm> {
  final _qty = TextEditingController();
  final _deduction = TextEditingController();
  final _note = TextEditingController();
  String _date = isoDate(DateTime.now());
  String? _productId;

  @override
  void dispose() {
    _qty.dispose();
    _deduction.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = RegisterScope.of(context).register;
    if (r.products.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Receive pieces')),
        body: const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Add a design and its piece rate first (the pattern icon on the '
            'home screen).',
          ),
        ),
      );
    }
    final product = r.productById(_productId ?? '') ?? r.products.first;
    final qty = parseQuantity(_qty.text);
    final qtyOk =
        qty != null &&
        qty > 0 &&
        (product.unit == PayUnit.metre || qty % 100 == 0);
    final wage = qtyOk ? scaleByCenti(product.ratePaise, qty) : 0;
    final deduction = _deduction.text.trim().isEmpty
        ? 0
        : parseRupees(_deduction.text);
    final deductionOk = deduction != null && deduction <= wage;
    final check = checkRate(
      ratePaise: product.ratePaise,
      daysPerUnitCenti: product.daysPerUnitCenti,
      minDailyWagePaise: r.settings.minDailyWagePaise,
    );

    return FormPage(
      title: 'Receive pieces',
      onSave: qtyOk && deductionOk
          ? () => _write(
              context,
              PieceReceipt(
                id: RegisterScope.read(context).newId('rc'),
                weaverId: widget.weaverId,
                date: _date,
                productId: product.id,
                productName: product.name,
                unit: product.unit,
                quantityCenti: qty,
                ratePaise: product.ratePaise,
                yarnGramsPerUnit: product.yarnGramsPerUnit,
                daysPerUnitCenti: product.daysPerUnitCenti,
                deductionPaise: deduction,
                note: _note.text.trim(),
              ),
            )
          : null,
      children: [
        DateField(value: _date, onChanged: (v) => setState(() => _date = v)),
        DropdownButtonFormField<String>(
          initialValue: product.id,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Design'),
          items: [
            for (final p in r.products)
              DropdownMenuItem(
                value: p.id,
                child: Text(
                  '${p.name} · ${formatRupees(p.ratePaise)}/${p.unit.singular}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() => _productId = v),
        ),
        TextField(
          controller: _qty,
          decoration: InputDecoration(
            labelText: product.unit == PayUnit.piece
                ? 'Pieces received'
                : 'Metres received (e.g. 12.5)',
            errorText: _qty.text.isEmpty || qtyOk
                ? null
                : product.unit == PayUnit.piece
                ? 'Whole pieces, more than 0'
                : 'Up to 2 decimals, more than 0',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
        TextField(
          controller: _deduction,
          decoration: InputDecoration(
            labelText: 'Deduction for defects, ₹ (optional)',
            errorText: deductionOk
                ? null
                : 'Not more than the wage for this lot',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
        TextField(
          controller: _note,
          decoration: const InputDecoration(
            labelText: 'Note / reason for deduction (optional)',
          ),
        ),
        FigureRow(
          'Wage for this lot',
          formatRupees(wage - (deductionOk ? deduction : 0)),
          bold: true,
        ),
        if (check == WageCheck.below)
          Text(
            'This design’s rate is below the daily minimum wage you entered in '
            'settings, at its standard loom days.',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}

class AdvanceForm extends StatefulWidget {
  const AdvanceForm({required this.weaverId, super.key});
  final String weaverId;

  @override
  State<AdvanceForm> createState() => _AdvanceFormState();
}

class _AdvanceFormState extends State<AdvanceForm> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _date = isoDate(DateTime.now());

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final amount = parseRupees(_amount.text);
    final ok = amount != null && amount > 0;
    return FormPage(
      title: 'Give advance',
      onSave: ok
          ? () => _write(
              context,
              Advance(
                id: RegisterScope.read(context).newId('adv'),
                weaverId: widget.weaverId,
                date: _date,
                amountPaise: amount,
                note: _note.text.trim(),
              ),
            )
          : null,
      children: [
        DateField(value: _date, onChanged: (v) => setState(() => _date = v)),
        TextField(
          controller: _amount,
          decoration: InputDecoration(
            labelText: 'Amount, ₹',
            errorText: _amount.text.isEmpty || ok
                ? null
                : 'Write it like 500 or 500.50',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
        TextField(
          controller: _note,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
      ],
    );
  }
}
