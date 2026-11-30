import 'package:chbp_connect/app/app.dart';
import 'package:chbp_connect/core/storage/preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> launch(
  WidgetTester tester, {
  Map<String, Object> values = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    'smartdtm.onboarded': true,
    ...values,
  });
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const ChbpApp(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 2300));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('application starts and French locale is visible', (
    tester,
  ) async {
    await launch(tester);
    expect(find.text('Accueil'), findsOneWidget);
  });
  testWidgets('saved English locale is restored', (tester) async {
    await launch(tester, values: {'smartdtm.language': 'en'});
    expect(find.text('Home'), findsOneWidget);
  });
  testWidgets('saved Russian locale renders without exceptions', (
    tester,
  ) async {
    await launch(tester, values: {'smartdtm.language': 'ru'});
    expect(find.text('Главная'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('unsupported language safely falls back through resolver', (
    tester,
  ) async {
    await launch(tester, values: {'smartdtm.language': 'de'});
    expect(find.text('Accueil'), findsOneWidget);
  });
  testWidgets('language changes immediately and persists', (tester) async {
    await launch(tester);
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('English'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);
    expect(
      (await SharedPreferences.getInstance()).getString('smartdtm.language'),
      'en',
    );
  });
  testWidgets('theme changes and persists', (tester) async {
    await launch(tester);
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    await tester.drag(
      find
          .ancestor(of: find.text('Sombre'), matching: find.byType(ListView))
          .first,
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sombre'));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getString('smartdtm.theme'),
      'dark',
    );
  });
}
