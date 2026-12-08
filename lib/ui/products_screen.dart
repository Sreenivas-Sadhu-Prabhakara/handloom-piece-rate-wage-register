import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/register.dart';
import '../domain/wages.dart';
import 'app_scope.dart';
import 'common.dart';

class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = RegisterScope.of(context).register;
    final minWage = r.settings.minDailyWagePaise;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Designs and piece rates')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const ProductForm()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add design'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (minWage <= 0)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Enter the daily minimum wage in settings to check each rate '
                'against it.',
              ),
            ),
          if (r.products.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text('No designs yet.')),
            ),
          for (final p in r.products)
            Card(
              child: ListTile(
                title: Text(p.name),
                subtitle: Text(_describe(p, minWage)),
                trailing: Text(
                  '${formatRupees(p.ratePaise)}/${p.unit.singular}',
                  style: TextStyle(
                    color:
                        checkRate(
                              ratePaise: p.ratePaise,
                              daysPerUnitCenti: p.daysPerUnitCenti,
                              minDailyWagePaise: minWage,
                            ) ==
                            WageCheck.below
                        ? scheme.error
                        : null,
                  ),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ProductForm(existing: p),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _describe(Product p, int minWage) {
    final parts = <String>[
      if (p.yarnGramsPerUnit > 0)
        'yarn ${formatKg(p.yarnGramsPerUnit)}/${p.unit.singular}',
      if (p.daysPerUnitCenti > 0)
        '${formatQuantity(p.daysPerUnitCenti)} loom days/${p.unit.singular}',
    ];
    final floor = minimumPieceRatePaise(
      daysPerUnitCenti: p.daysPerUnitCenti,
      minDailyWagePaise: minWage,
    );
    switch (checkRate(
      ratePaise: p.ratePaise,
      daysPerUnitCenti: p.daysPerUnitCenti,
      minDailyWagePaise: minWage,
    )) {
      case WageCheck.below:
        parts.add('BELOW minimum: needs ${formatRupees(floor!)}');
      case WageCheck.meets:
        parts.add('meets minimum (${formatRupees(floor!)})');
      case WageCheck.unknown:
        break;
    }
    return parts.join(' · ');
  }
}

class ProductForm extends StatefulWidget {
  const ProductForm({this.existing, super.key});
  final Product? existing;

  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _rate = TextEditingController(
    text: widget.existing == null
        ? ''
        : paiseToDecimal(widget.existing!.ratePaise),
  );
  late final _yarn = TextEditingController(
    text: (widget.existing?.yarnGramsPerUnit ?? 0) > 0
        ? formatKg(widget.existing!.yarnGramsPerUnit).replaceAll(' kg', '')
        : '',
  );
  late final _days = TextEditingController(
    text: (widget.existing?.daysPerUnitCenti ?? 0) > 0
        ? formatQuantity(widget.existing!.daysPerUnitCenti)
        : '',
  );
  late PayUnit _unit = widget.existing?.unit ?? PayUnit.piece;

  @override
  void dispose() {
    for (final c in [_name, _rate, _yarn, _days]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _optional(String text, int? Function(String) parse) =>
      text.trim().isEmpty ? 0 : parse(text);

  @override
  Widget build(BuildContext context) {
    final rate = parseRupees(_rate.text);
    final yarn = _optional(_yarn.text, parseKg);
    final days = _optional(_days.text, parseQuantity);
    final ok =
        _name.text.trim().isNotEmpty &&
        rate != null &&
        rate > 0 &&
        yarn != null &&
        days != null;
    void changed(String _) => setState(() {});
    final store = RegisterScope.read(context);
    return FormPage(
      title: widget.existing == null ? 'Add design' : 'Edit design',
      onSave: ok
          ? () async {
              final p = Product(
                id: widget.existing?.id ?? store.newId('p'),
                name: _name.text.trim(),
                unit: _unit,
                ratePaise: rate,
                yarnGramsPerUnit: yarn,
                daysPerUnitCenti: days,
              );
              final error = await store.apply((r) => r.withProduct(p));
              if (!context.mounted) return;
              if (error != null) return showMessage(context, error);
              Navigator.pop(context);
            }
          : null,
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(
            labelText: 'Design (e.g. Silk saree 6.2 m, korvai border)',
          ),
          onChanged: changed,
        ),
        SegmentedButton<PayUnit>(
          segments: const [
            ButtonSegment(value: PayUnit.piece, label: Text('Paid per piece')),
            ButtonSegment(value: PayUnit.metre, label: Text('Paid per metre')),
          ],
          selected: {_unit},
          onSelectionChanged: (v) => setState(() => _unit = v.first),
        ),
        TextField(
          controller: _rate,
          decoration: InputDecoration(
            labelText: 'Piece rate, ₹ per ${_unit.singular}',
            errorText: _rate.text.isEmpty || (rate != null && rate > 0)
                ? null
                : 'Write it like 1800 or 45.50',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: changed,
        ),
        TextField(
          controller: _yarn,
          decoration: InputDecoration(
            labelText: 'Yarn per ${_unit.singular}, kg (optional)',
            helperText: 'Used to work out how much issued yarn is still out',
            errorText: yarn == null ? 'Up to 3 decimals' : null,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: changed,
        ),
        TextField(
          controller: _days,
          decoration: InputDecoration(
            labelText: 'Loom days per ${_unit.singular} (optional)',
            helperText: 'Used to compare the rate with the daily minimum wage',
            errorText: days == null ? 'Up to 2 decimals' : null,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: changed,
        ),
        const Text(
          'Changing a rate applies to pieces received from now on. Lots already '
          'received keep the rate they were received at.',
        ),
      ],
    );
  }
}
