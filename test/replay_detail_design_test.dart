import 'package:chbp_connect/app/theme/app_theme.dart';
import 'package:chbp_connect/core/localization/localized_text.dart';
import 'package:chbp_connect/core/storage/preferences.dart';
import 'package:chbp_connect/features/home/presentation/screens.dart';
import 'package:chbp_connect/features/replays/domain/media_models.dart';
import 'package:chbp_connect/features/replays/presentation/replay_providers.dart';
import 'package:chbp_connect/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final replay = Replay(
    id: '9',
    slug: 'emission',
    title: const LocalizedText({'fr': 'LOSAMBO YA POKWA'}),
    shortDescription: const LocalizedText({'fr': 'Une émission de prière.'}),
    fullDescription: const LocalizedText({}),
    videoUrl: 'https://example.test/video.mp4',
    videoType: VideoType.mp4,
    categoryId: '1',
    categoryName: const LocalizedText({'fr': 'Prière'}),
    presenter: '',
    broadcastDate: DateTime(2026, 11, 30),
    duration: const Duration(minutes: 24),
    tags: const [],
  );

  testWidgets(
    'replay detail keeps its actions and fits mobile and desktop themes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final (size, mode) in [
        (const Size(390, 844), ThemeMode.light),
        (const Size(1440, 900), ThemeMode.dark),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              replayDetailsProvider('9').overrideWith((ref) async => replay),
            ],
            child: MaterialApp(
              locale: const Locale('fr'),
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: mode,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const ReplayDetailScreen(id: '9'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('LOSAMBO YA POKWA'), findsOneWidget);
        expect(find.text('À PROPOS DE CETTE ÉMISSION'), findsOneWidget);
        expect(find.text('Mes téléchargements'), findsOneWidget);
        expect(find.text('Favori'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
