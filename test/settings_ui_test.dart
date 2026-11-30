import 'package:chbp_connect/app/theme/app_theme.dart';
import 'package:chbp_connect/core/constants/app_assets.dart';
import 'package:chbp_connect/core/storage/preferences.dart';
import 'package:chbp_connect/features/home/presentation/settings_screen.dart';
import 'package:chbp_connect/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<SharedPreferences> showSettings(
    WidgetTester tester, {
    Size size = const Size(393, 852),
    ThemeMode theme = ThemeMode.light,
    double textScale = 1,
    String version = '9.8.7',
    Future<bool> Function(Uri)? socialLauncher,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: theme,
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: SettingsScreen(
              socialLauncher: socialLauncher,
              packageInfo: Future.value(
                PackageInfo(
                  appName: 'SmartDTM',
                  packageName: 'chbp_connect',
                  version: version,
                  buildNumber: '42',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  testWidgets('identity, support and metadata appear without legacy name', (
    tester,
  ) async {
    await showSettings(tester);
    expect(find.text('SmartDTM'), findsWidgets);
    expect(find.text('CHBP'), findsNothing);
    expect(find.byKey(const Key('settings-brand-header')), findsOneWidget);
    expect(find.text('Tester les services'), findsNothing);
    expect(find.text('Connexion SmartDTM'), findsNothing);
    final images = tester.widgetList<Image>(find.byType(Image));
    expect(
      images.any(
        (image) =>
            image.image is AssetImage &&
            (image.image as AssetImage).assetName == AppAssets.appIcon,
      ),
      isTrue,
    );
    expect(find.text('+243 816974192'), findsNothing);
    await tester.scrollUntilVisible(find.text('Powered by FraiseTech'), 200);
    expect(find.text('Powered by FraiseTech'), findsOneWidget);
    expect(find.text('Version 9.8.7 (42)'), findsOneWidget);
    expect(find.text('Licences des Bibles'), findsOneWidget);
    expect(find.text('Licences des composants'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('language and theme use existing persisted settings', (
    tester,
  ) async {
    final prefs = await showSettings(tester);
    await tester.tap(find.byKey(const Key('settings-language-en')));
    await tester.pumpAndSettle();
    expect(prefs.getString('smartdtm.language'), 'en');
    await tester.tap(find.byKey(const Key('settings-theme-dark')));
    await tester.pumpAndSettle();
    expect(prefs.getString('smartdtm.theme'), 'dark');
  });

  testWidgets('unverified contact details are not shown', (tester) async {
    await showSettings(tester, size: const Size(1024, 768));
    expect(find.text('+243 816974192'), findsNothing);
    expect(find.byKey(const Key('settings-call-support')), findsNothing);
  });

  testWidgets('all church social links open the supplied destinations', (tester) async {
    final opened = <Uri>[];
    await showSettings(tester, socialLauncher: (uri) async {
      opened.add(uri);
      return true;
    });
    for (final name in ['whatsapp', 'facebook', 'instagram', 'youtube', 'tiktok', 'x']) {
      final target = find.byKey(Key('settings-social-$name'));
      await tester.scrollUntilVisible(target, 180);
      await tester.tap(target);
      await tester.pump();
    }
    expect(opened, hasLength(6));
    expect(opened.first.toString(), 'https://whatsapp.com/channel/0029Vb6yPB3DZ4LgSBgg7H1h');
    expect(opened.last.toString(), 'https://x.com/eglisedtm');
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(320, 640),
    const Size(360, 800),
    const Size(393, 852),
    const Size(600, 960),
    const Size(768, 1024),
    const Size(1024, 768),
    const Size(1366, 768),
    const Size(1920, 1080),
  ]) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('no layout exception at $size in $theme', (tester) async {
        await showSettings(tester, size: size, theme: theme);
        await tester.scrollUntilVisible(
          find.text('Powered by FraiseTech'),
          250,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('enlarged text and long version remain scrollable on a phone', (
    tester,
  ) async {
    await showSettings(
      tester,
      size: const Size(320, 640),
      textScale: 1.5,
      version: '2026.11.14.123456789',
    );
    await tester.scrollUntilVisible(find.text('Powered by FraiseTech'), 250);
    expect(tester.takeException(), isNull);
  });
}
