import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chbp_connect/features/replays/data/hosted_media_url.dart';
import 'package:chbp_connect/features/replays/data/replay_dto.dart';
import 'package:chbp_connect/features/replays/data/replay_repositories.dart';
import 'package:chbp_connect/features/replays/presentation/hosted_home_preview.dart';
import 'package:chbp_connect/features/replays/presentation/replay_providers.dart';
import 'package:chbp_connect/features/replays/presentation/vod_playlists.dart';
import 'package:chbp_connect/core/network/api_client.dart';
import 'package:chbp_connect/core/config/environment.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const file = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.mp4';
  final base = {
    'id': 7,
    'tenant_id': 1,
    'source_type': 'SMARTDTM_HOSTED_REPLAY',
    'video_type': 'mp4',
    'video_url': '/uploads/replays/1/2026/11/$file',
  };

  test('valid local paths resolve to the VOD origin', () {
    for (final path in [
      '/uploads/replays/1/2026/11/$file',
      'uploads/replays/1/2026/11/$file',
    ]) {
      final row = {...base, 'video_url': path};
      expect(HostedMediaUrl.isReplay(row), isTrue);
      expect(
        ReplayDto(row).toDomain().videoUrl,
        'https://eglisedtm.org/uploads/replays/1/2026/11/$file',
      );
    }
  });

  test('maps the server playback count into the replay detail', () {
    expect(ReplayDto({...base, 'view_count': '12'}).toDomain().viewCount, 12);
    expect(ReplayDto(base).toDomain().viewCount, 0);
  });

  test('rejects foreign origins and another tenant path', () {
    expect(
      HostedMediaUrl.isReplay({
        ...base,
        'video_url': 'https://live.fermekilo6.com/uploads/replays/1/old.mp4',
      }),
      isFalse,
    );
    expect(
      HostedMediaUrl.isReplay({
        ...base,
        'video_url': 'https://youtube.com/watch.mp4',
      }),
      isFalse,
    );
    expect(
      HostedMediaUrl.isReplay({
        ...base,
        'video_url': '/uploads/replays/2/2026/11/$file',
      }),
      isFalse,
    );
    expect(
      HostedMediaUrl.isReplay({
        ...base,
        'video_url': 'https://eglisedtm.org.evil.test/a.mp4',
      }),
      isFalse,
    );
  });

  test('accepts the hosted video source marker and resolves its thumbnail', () {
    final row = {
      ...base,
      'source_type': 'SMARTDTM_HOSTED_VIDEO',
      'thumbnail': '/uploads/replays/thumbnails/1/a.jpg',
    };
    expect(HostedMediaUrl.isReplay(row), isTrue);
    expect(
      ReplayDto(row).toDomain().thumbnailUrl,
      'https://eglisedtm.org/uploads/replays/thumbnails/1/a.jpg',
    );
  });

  test('HTTP 500 is not replaced by a cached VOD catalogue', () async {
    SharedPreferences.setMockInitialValues({
      'smartdtm.replays.cache.v1':
          '[{"id":7,"tenant_id":1,"source_type":"SMARTDTM_HOSTED_REPLAY","video_type":"mp4","video_url":"/uploads/replays/1/2026/11/$file"}]',
    });
    final preferences = await SharedPreferences.getInstance();
    final client = ApiClient(
      const ApiConfig(baseUrl: 'https://smartdtm.example/api/v1'),
      client: MockClient((_) async => http.Response('server error', 500)),
    );
    final repository = RestReplayRepository(client, preferences: preferences);
    await expectLater(repository.getReplays(), throwsException);
    client.close();
  });

  test('catalogue continues past ten full pages', () async {
    var requests = 0;
    final client = ApiClient(
      const ApiConfig(baseUrl: 'https://smartdtm.example/api/v1'),
      client: MockClient((request) async {
        requests++;
        final page = int.parse(request.url.queryParameters['page']!);
        final rows = page <= 11
            ? List.generate(
                100,
                (index) => {...base, 'id': (page - 1) * 100 + index + 1},
              )
            : <Map<String, Object>>[];
        return http.Response(
          jsonEncode({
            'success': true,
            'data': rows,
            'meta': {},
            'error': null,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final videos = await RestReplayRepository(client).getReplays();
    expect(videos.length, 1100);
    expect(requests, 12);
    client.close();
  });

  testWidgets('home video cards reflow when the window narrows', (
    tester,
  ) async {
    final videos = List.generate(
      3,
      (index) => ReplayDto({
        ...base,
        'id': index + 1,
        'title': 'Vidéo ${index + 1}',
      }).toDomain(),
    );
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 900);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          replayCatalogueProvider.overrideWith((ref) async => videos),
          vodPlaylistsProvider.overrideWith((ref) async => []),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: HostedHomePreview()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cards = find.descendant(
      of: find.byType(HostedHomePreview),
      matching: find.byType(Card),
    );
    expect(cards, findsNWidgets(3));
    expect(
      tester.getTopLeft(cards.at(0)).dy,
      tester.getTopLeft(cards.at(1)).dy,
    );
    tester.view.physicalSize = const Size(400, 900);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(cards.at(1)).dy,
      greaterThan(tester.getTopLeft(cards.at(0)).dy),
    );
  });
}
