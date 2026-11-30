import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:chbp_connect/features/youtube/presentation/smartdtm_welcome_panel.dart';

void main() {
  for (final width in [360.0, 768.0, 1440.0]) {
    testWidgets('welcome panel fits width $width and opens sections', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var videos = 0;
      var live = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SmartDtmWelcomePanel(
                  onVideos: () => videos++,
                  onLive: () => live++,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Explorer les vidéos'), findsOneWidget);
      await tester.tap(find.text('Explorer les vidéos'));
      await tester.tap(find.text('Voir les directs'));
      expect(videos, 1);
      expect(live, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
