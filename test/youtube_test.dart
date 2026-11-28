import 'dart:convert';
import 'package:chbp_connect/core/storage/preferences.dart';
import 'package:chbp_connect/features/home/presentation/screens.dart';
import 'package:chbp_connect/l10n/app_localizations.dart';
import 'package:chbp_connect/features/youtube/data/youtube_repository.dart';
import 'package:chbp_connect/features/youtube/presentation/youtube_catalog_screen.dart';
import 'package:chbp_connect/features/youtube/presentation/youtube_player_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> sampleVideo({String state = 'completed'}) => {
  'id': 1,
  'youtube_video_id': 'Abcdefghi12',
  'title': 'Culte du dimanche',
  'broadcast_type': state,
  'is_embeddable': true,
  'church_name': 'Église A',
  'description': 'Description',
  'stale': false,
};

class FakeYoutubeRepository extends YoutubeRepository {
  FakeYoutubeRepository({
    this.fail = false,
    this.empty = false,
    this.upcomingLive = false,
    this.videoState = 'completed',
  }) : super(
         'https://backend.invalid/api/youtube',
         client: MockClient((_) async => throw StateError('Unexpected HTTP')),
       );
  final bool fail, empty, upcomingLive;
  final String videoState;
  final calls = <String>[];
  @override
  Future<YoutubePage> list(
    String resource, {
    Map<String, String>? query,
  }) async {
    calls.add('$resource:${query?['q'] ?? ''}');
    if (fail) throw StateError('offline');
    if (empty || resource == '/channels') return const YoutubePage([], {});
    if (resource == '/videos' && query?['type'] == 'upcoming') {
      return YoutubePage(
        upcomingLive ? [sampleVideo(state: 'upcoming')] : const [],
        const {},
      );
    }
    return YoutubePage([
      sampleVideo(
        state: resource == '/live'
            ? (upcomingLive ? 'upcoming' : 'live')
            : 'completed',
      ),
    ], {});
  }

  @override
  Future<Map<String, dynamic>> video(String id) async =>
      sampleVideo(state: videoState);
}

Widget host(YoutubeRepository repo, Widget child, {SharedPreferences? prefs}) =>
    ProviderScope(
      overrides: [
        youtubeRepositoryProvider.overrideWithValue(repo),
        if (prefs != null) sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('fr')],
        home: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets('main navigation replaces churches with local Bible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final repo = FakeYoutubeRepository(empty: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          youtubeRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('fr')],
          home: MainShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.byTooltip('Églises'), findsNothing);
    await tester.tap(find.byTooltip('Bible'));
    await tester.pump();
    expect(find.text('Bible'), findsWidgets);
    tester.view.physicalSize = const Size(1024, 768);
    await tester.pump();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    repo.close();
  });
  test('repository uses PHP contract and keeps pagination/freshness', () async {
    final repo = YoutubeRepository(
      'https://backend.invalid/api/youtube',
      client: MockClient((request) async {
        expect(request.url.host, 'backend.invalid');
        expect(request.url.path, '/api/youtube/videos');
        expect(request.url.queryParameters, {'q': 'culte', 'page': '2'});
        expect(request.url.queryParameters.containsKey('key'), false);
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [sampleVideo()],
            'meta': {'has_more': true, 'stale': true},
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final result = await repo.list(
      '/videos',
      query: {'q': 'culte', 'page': '2'},
    );
    expect(result.hasMore, true);
    expect(result.stale, true);
    expect(result.items.single['youtube_video_id'], 'Abcdefghi12');
    repo.close();
  });
  test('repository refuses unsuccessful and malformed responses', () async {
    for (final response in [
      http.Response('{}', 503),
      http.Response('not json', 200),
      http.Response('{"success":false}', 200),
    ]) {
      final repo = YoutubeRepository(
        'https://backend.invalid',
        client: MockClient((_) async => response),
      );
      await expectLater(repo.list('/videos'), throwsA(anything));
      repo.close();
    }
  });
  test('stale live is never labelled as live', () {
    expect(
      youtubeStateLabel({...sampleVideo(state: 'live'), 'stale': true}),
      'État à confirmer',
    );
    expect(youtubeStateLabel(sampleVideo(state: 'live')), 'En direct');
    expect(
      youtubeStateLabel(sampleVideo(state: 'unknown')),
      'État à confirmer',
    );
    expect(youtubeStateLabel(sampleVideo()), 'Rediffusion');
  });
  test(
    'official iframe keeps host distinct from application origin and resumes',
    () {
      final html = youtubeEmbedHtml(
        'Abcdefghi12',
        'https://cd.chbp.connect',
        42,
      );
      expect(html, contains('https://www.youtube.com/iframe_api'));
      expect(html, contains('"host":"https://www.youtube.com"'));
      expect(html, contains('"origin":"https://cd.chbp.connect"'));
      expect(html, contains('"start":42'));
      expect(html, contains('"autoplay":0'));
      expect(html, contains("player.playVideo()"));
      expect(html, contains("onAutoplayBlocked"));
      expect(html, contains("window.flutter_inappwebview.callHandler"));
      expect(html, isNot(contains('googleapis.com')));
      expect(
        () => youtubeEmbedHtml('<script>', 'https://cd.chbp.connect', 0),
        throwsFormatException,
      );
    },
  );
  testWidgets('empty catalogue has honest empty state', (tester) async {
    final repo = FakeYoutubeRepository(empty: true);
    await tester.pumpWidget(
      host(repo, const YoutubeCatalogScreen(section: YoutubeSection.live)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aucun direct en cours pour le moment.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.close();
  });
  testWidgets('scheduled video is not presented as an active live', (
    tester,
  ) async {
    final repo = FakeYoutubeRepository(upcomingLive: true);
    await tester.pumpWidget(
      host(repo, const YoutubeCatalogScreen(section: YoutubeSection.live)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aucun direct en cours pour le moment.'), findsOneWidget);
    expect(find.text('Culte du dimanche'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.close();
  });
  testWidgets('failed live catalogue offers retry without fabricated items', (
    tester,
  ) async {
    final repo = FakeYoutubeRepository(fail: true);
    await tester.pumpWidget(
      host(repo, const YoutubeCatalogScreen(section: YoutubeSection.live)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Réessayer'), findsOneWidget);
    expect(find.text('Culte du dimanche'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    repo.close();
  });
  testWidgets('inactive tab sends no request until opened', (tester) async {
    final repo = FakeYoutubeRepository();
    await tester.pumpWidget(
      host(
        repo,
        const YoutubeCatalogScreen(section: YoutubeSection.live, active: false),
      ),
    );
    await tester.pump(const Duration(seconds: 61));
    expect(repo.calls, isEmpty);
    await tester.pumpWidget(
      host(repo, const YoutubeCatalogScreen(section: YoutubeSection.live)),
    );
    await tester.pumpAndSettle();
    expect(repo.calls, isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    repo.close();
  });
  testWidgets('replays never query the YouTube catalogue', (tester) async {
    final repo = FakeYoutubeRepository();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      host(
        repo,
        const YoutubeCatalogScreen(section: YoutubeSection.replays),
        prefs: prefs,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ReplaysScreen), findsOneWidget);
    expect(repo.calls, isEmpty);
    await tester.pumpWidget(const SizedBox());
    repo.close();
  });
  testWidgets('player shows branded poster and one play action before loading', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakeYoutubeRepository();
    await tester.pumpWidget(host(repo, const YoutubePlayerScreen(id: '1')));
    await tester.pumpAndSettle();
    expect(find.text('Lire la vidéo'), findsOneWidget);
    expect(find.text('Ouvrir dans YouTube'), findsNothing);
    expect(find.byType(Image), findsOneWidget);
    // No native WebView is constructed before the play action; no YouTube traffic.
    expect(find.text('Culte du dimanche'), findsOneWidget);
    for (final size in [
      const Size(320, 640),
      const Size(360, 800),
      const Size(393, 852),
      const Size(768, 1024),
      const Size(1024, 768),
      const Size(1366, 768),
      const Size(1920, 1080),
    ]) {
      tester.view.physicalSize = size;
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'Viewport $size');
    }
    await tester.pumpWidget(const SizedBox());
    repo.close();
  });
  testWidgets('active live keeps its badge on the player page', (tester) async {
    final repo = FakeYoutubeRepository(videoState: 'live');
    await tester.pumpWidget(host(repo, const YoutubePlayerScreen(id: '1')));
    await tester.pumpAndSettle();
    expect(find.text('Lire la vidéo'), findsOneWidget);
    expect(find.text('EN DIRECT'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.close();
  });
}
