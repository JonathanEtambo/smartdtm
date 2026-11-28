import 'package:chbp_connect/app/app.dart';
import 'package:chbp_connect/app/theme/app_colors.dart';
import 'package:chbp_connect/app/theme/app_theme.dart';
import 'package:chbp_connect/core/config/tenant_branding_config.dart';
import 'package:chbp_connect/core/constants/app_assets.dart';
import 'package:chbp_connect/core/storage/preferences.dart';
import 'package:chbp_connect/core/widgets/chbp_logo.dart';
import 'package:chbp_connect/features/youtube/presentation/youtube_catalog_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> launchPremium(
  WidgetTester tester, {
  String language = 'fr',
  String theme = 'system',
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  SharedPreferences.setMockInitialValues({
    'smartdtm.onboarded': true,
    'smartdtm.language': language,
    'smartdtm.theme': theme,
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
  test('official logo and preview assets load', () async {
    expect(
      (await rootBundle.load(AppAssets.logo)).lengthInBytes,
      greaterThan(0),
    );
    expect(
      (await rootBundle.load(AppAssets.homePreviewVideo)).lengthInBytes,
      greaterThan(0),
    );
  });
  test('white-label default uses official branding', () {
    expect(TenantBrandingConfig.chbp.logoAsset, AppAssets.logo);
    expect(TenantBrandingConfig.chbp.accentColor, AppColors.electricCyan);
  });
  testWidgets('SmartDTM branding and video catalogue render', (tester) async {
    await launchPremium(tester);
    expect(find.byType(ChbpLogo), findsWidgets);
    expect(find.byType(YoutubeCatalogScreen), findsWidgets);
  });
  testWidgets('preview fallback keeps official logo visible', (tester) async {
    await launchPremium(tester);
    expect(find.byType(Image), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  testWidgets('light theme remains readable', (tester) async {
    await launchPremium(tester, theme: 'light');
    expect(
      Theme.of(tester.element(find.byType(YoutubeCatalogScreen).first)).brightness,
      Brightness.light,
    );
  });
  testWidgets('dark theme uses deep navy', (tester) async {
    await launchPremium(tester, theme: 'dark');
    final context = tester.element(find.byType(YoutubeCatalogScreen).first);
    expect(Theme.of(context).scaffoldBackgroundColor, AppColors.deepNavy);
  });
  testWidgets('Russian premium home has no overflow', (tester) async {
    await launchPremium(tester, language: 'ru', size: const Size(360, 640));
    expect(find.text('Главная'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('bottom navigation still exposes five destinations', (
    tester,
  ) async {
    await launchPremium(tester);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
  });
  testWidgets('watch live action opens live screen', (tester) async {
    await launchPremium(tester);
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pump();
    expect(find.text('Direct'), findsWidgets);
  });
  for (final size in [
    const Size(390, 844),
    const Size(430, 932),
    const Size(844, 390),
  ]) {
    testWidgets(
      'premium home has no overflow at ${size.width}x${size.height}',
      (tester) async {
        await launchPremium(tester, size: size);
        expect(find.byType(YoutubeCatalogScreen), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('Russian main tabs remain navigable', (tester) async {
    await launchPremium(tester, language: 'ru', size: const Size(360, 640));
    for (var destination = 1; destination < 5; destination++) {
      await tester.tap(find.byType(NavigationDestination).at(destination));
      // The live tab deliberately owns delayed reconnect timers. A fixed pump
      // validates navigation without waiting for a network retry loop to end.
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    }
  });
  test('brand themes expose official colors', () {
    expect(AppTheme.dark().colorScheme.primary, AppColors.electricCyan);
    expect(AppTheme.light().colorScheme.primary, AppColors.royalBlue);
  });
}
