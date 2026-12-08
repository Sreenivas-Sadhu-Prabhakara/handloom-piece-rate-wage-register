import 'package:flutter/material.dart';

import '../domain/register.dart';
import '../domain/slip.dart';
import 'app_scope.dart';
import 'common.dart';

class SlipScreen extends StatelessWidget {
  const SlipScreen({required this.paymentId, super.key});
  final String paymentId;

  @override
  Widget build(BuildContext context) {
    final r = RegisterScope.of(context).register;
    final p = r.entryById(paymentId);
    if (p is! Payment) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Payment not found.')),
      );
    }
    final slip = buildSlip(r, p);
    return Scaffold(
      appBar: AppBar(title: Text('Slip ${p.slipNo}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: SelectableText(
                  slip,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => copyText(context, slip, 'Slip'),
                  child: const Text('Copy'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () =>
                      shareText(context, slip, 'Wage slip ${p.slipNo}'),
                  child: const Text('Share / print'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'To print, share the slip to your printer’s app (a Bluetooth '
            'thermal printer app, or a PDF/print service).',
          ),
        ],
      ),
    );
  }
}
