import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handloom_wage_register/data/register_repository.dart';
import 'package:handloom_wage_register/data/register_store.dart';
import 'package:handloom_wage_register/domain/register.dart';
import 'package:handloom_wage_register/main.dart';

import 'fixtures.dart';

/// Runs the real widget tree over a register held in memory: a design, a
/// weaver, an advance, a lot of pieces, a payment and its slip.
Future<RegisterStore> pumpApp(
  WidgetTester tester, {
  Register initial = Register.empty,
  double height = 1000,
}) async {
  tester.view.physicalSize = Size(360, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = RegisterStore(RegisterRepository.unavailable(), initial);
  await tester.pumpWidget(WageRegisterApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an empty register points at the first steps', (tester) async {
    await pumpApp(tester);
    expect(find.text('Wage register'), findsOneWidget);
    expect(find.text('No weavers yet. Add the first one.'), findsOneWidget);
    expect(
      find.text('Set up your designs and piece rates first'),
      findsOneWidget,
    );
    expect(find.textContaining('no storage'), findsOneWidget);
  });

  testWidgets('design → weaver → advance → pieces → pay → slip', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await tapText(tester, 'Set up your designs and piece rates first');
    await tapText(tester, 'Add design');
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Silk saree');
    await tester.enterText(fields.at(1), '1800');
    await tester.enterText(fields.at(2), '0.450');
    await tester.enterText(fields.at(3), '4.5');
    await tester.pumpAndSettle();
    await tapText(tester, 'Save');
    expect(find.text('Silk saree'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tapText(tester, 'Add weaver');
    await tester.enterText(find.byType(TextField).at(0), 'Lakshmi');
    await tester.enterText(find.byType(TextField).at(3), '1234');
    await tester.pumpAndSettle();
    expect(find.text('e-Shram UAN has 12 digits (this has 4)'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField).at(3), '1234 5678 9012');
    await tester.pumpAndSettle();
    await tapText(tester, 'Save');
    expect(store.register.weavers.single.eShramUan, '123456789012');

    await tapText(tester, 'Lakshmi');
    expect(find.text('Nothing to pay yet'), findsOneWidget);

    await tapText(tester, 'Give advance');
    await tester.enterText(find.byType(TextField).at(0), '1000');
    await tester.pumpAndSettle();
    await tapText(tester, 'Save');

    await tapText(tester, 'Receive pieces');
    await tester.enterText(find.byType(TextField).at(0), '2');
    await tester.pumpAndSettle();
    expect(find.text('₹3,600.00'), findsOneWidget);
    await tapText(tester, 'Save');

    // ₹3,600 earned; 50% cap is ₹1,800 but only ₹1,000 is owed.
    expect(find.text('₹2,600.00'), findsWidgets);
    await tapText(tester, 'Pay and print slip');
    expect(find.text('Pay ₹2,600.00'), findsOneWidget);
    expect(store.register.entries.whereType<Payment>(), isEmpty);
    await tapText(tester, 'Pay ₹2,600.00');

    expect(find.text('Slip 1'), findsOneWidget);
    expect(find.textContaining('NET PAID (Cash)'), findsOneWidget);
    expect(find.text('Share / print'), findsOneWidget);
    final p = store.register.entries.whereType<Payment>().single;
    expect(p.netPaise, 260000);
    expect(p.recoveryPaise, 100000);
    expect(store.register.advanceOutstanding(p.weaverId), 0);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('a saved limit over 50% is named and changed on a tap, '
        'text x$scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = await pumpApp(
        tester,
        height: 2400,
        initial: workedExample().copyWith(
          settings: const Settings(maxRecoveryPercent: 70),
        ),
      );
      await tapText(tester, 'Lakshmi');
      await tapText(tester, 'Pay and print slip');
      // 70% of the ₹4,057.38 earned = ₹2,840.16, as the saved choice always was.
      expect(find.text('2840.16'), findsOneWidget);
      expect(find.textContaining('Your saved limit is 70%'), findsOneWidget);
      expect(store.register.settings.maxRecoveryPercent, 70);

      await tapText(tester, 'Use 50%');
      expect(store.register.settings.maxRecoveryPercent, 50);
      expect(find.textContaining('Your saved limit'), findsNothing);
      expect(find.text('1978.69'), findsOneWidget);
      expect(find.text('Pay ₹2,078.69'), findsOneWidget);
    });
  }

  testWidgets('settings names a saved limit over 50% and takes 50%', (
    tester,
  ) async {
    final store = await pumpApp(
      tester,
      height: 2400,
      initial: workedExample().copyWith(
        settings: const Settings(maxRecoveryPercent: 100),
      ),
    );
    await tester.tap(find.byTooltip('Settings and export'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your saved limit is 100%'), findsOneWidget);
    await tapText(tester, 'Use 50%');
    expect(store.register.settings.maxRecoveryPercent, 50);
    expect(find.textContaining('Your saved limit'), findsNothing);
    expect(find.widgetWithText(TextField, '50'), findsOneWidget);
  });

  testWidgets('deductions over the limit are called out before paying', (
    tester,
  ) async {
    await pumpApp(
      tester,
      height: 2400,
      initial: const Register()
          .withWeaver(lakshmi)
          .withEntry(receiptOf(saree, 100, id: 'r', deductionPaise: 120000)),
    );
    await tapText(tester, 'Lakshmi');
    expect(
      find.textContaining('Quality deductions alone are ₹300.00 over the 50%'),
      findsOneWidget,
    );
    await tapText(tester, 'Pay and print slip');
    final warning = find.textContaining(
      'Quality deductions alone are ₹300.00 over the 50%',
    );
    expect(warning, findsOneWidget);
    // Above the figures, so it is on screen while the Pay button is.
    expect(
      tester.getTopLeft(warning).dy,
      lessThan(tester.getTopLeft(find.text('Gross wages')).dy),
    );
  });
}
