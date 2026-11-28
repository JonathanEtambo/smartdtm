import 'package:chbp_connect/features/channels/data/channel_repository.dart';
import 'package:chbp_connect/features/channels/domain/channel.dart';
import 'package:chbp_connect/features/channels/presentation/channel_screens.dart';
import 'package:chbp_connect/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = Channel(
    id: 1,
    name: 'CHBP Télévision Internationale et Culturelle',
    slug: 'chbp-tv',
    streamUrl: 'https://stream.example.com/chbp-tv/index.m3u8',
    status: 'offline',
  );

  for (final width in [320.0, 360.0, 375.0, 390.0, 430.0]) {
    testWidgets('channel page has no overflow at ${width.toInt()} px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            channelsProvider.overrideWith(
              (_) async => const ChannelFeed([channel]),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ChannelListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;

      expect(
        errors.where(
          (error) => error.exceptionAsString().contains('overflowed by'),
        ),
        isEmpty,
      );
      expect(find.byType(ChannelListScreen), findsOneWidget);
    });
  }
}
