import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/wages.dart';
import 'app_scope.dart';
import 'products_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'weaver_form.dart';
import 'weaver_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final r = store.register;
    final rows = positions(r);
    final totalDue = rows.fold(
      0,
      (s, p) => s + (p.duePaise > 0 ? p.duePaise : 0),
    );
    final totalAdvance = rows.fold(
      0,
      (s, p) => s + (p.advancePaise > 0 ? p.advancePaise : 0),
    );
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          r.settings.unitName.isEmpty ? 'Wage register' : r.settings.unitName,
        ),
        actions: [
          IconButton(
            tooltip: 'Designs and rates',
            icon: const Icon(Icons.style_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ProductsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Settings and export',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const WeaverForm()),
        ),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add weaver'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (!store.isPersistent || store.saveError != null)
            Card(
              color: scheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  store.saveError ??
                      'This device gave the app no storage. Entries work but '
                          'will be lost when the app closes.',
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Due to weavers now', style: text.titleMedium),
                  Text(
                    formatRupees(totalDue),
                    style: text.headlineMedium?.copyWith(
                      color: AppTheme.dueColor(totalDue, scheme),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'After advance recovery. Advances out: '
                    '${formatRupees(totalAdvance)}',
                  ),
                ],
              ),
            ),
          ),
          if (r.products.isEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.style_outlined),
                title: const Text('Set up your designs and piece rates first'),
                subtitle: const Text('Pieces are received against a design.'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ProductsScreen(),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text('No weavers yet. Add the first one.')),
            ),
          for (final p in rows)
            Card(
              child: ListTile(
                title: Text(p.weaver.name, style: text.titleMedium),
                subtitle: Text(
                  [
                    if (p.weaver.village.isNotEmpty) p.weaver.village,
                    if (p.unpaidLots > 0) '${p.unpaidLots} unpaid lot(s)',
                    if (p.advancePaise > 0)
                      'advance ${formatRupees(p.advancePaise)}',
                    if (p.yarnGrams != 0) 'yarn ${formatKg(p.yarnGrams)}',
                  ].join(' · '),
                ),
                trailing: Text(
                  formatRupees(p.duePaise),
                  style: text.titleMedium?.copyWith(
                    color: AppTheme.dueColor(p.duePaise, scheme),
                  ),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => WeaverScreen(weaverId: p.weaver.id),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
