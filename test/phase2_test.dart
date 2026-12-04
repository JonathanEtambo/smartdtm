import 'dart:convert';
import 'package:chbp_connect/core/config/environment.dart';
import 'package:chbp_connect/core/errors/app_exception.dart';
import 'package:chbp_connect/core/network/api_client.dart';
import 'package:chbp_connect/features/replays/data/replay_dto.dart';
import 'package:chbp_connect/features/replays/data/replay_repositories.dart';
import 'package:chbp_connect/features/video_player/playback_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('multilingual JSON parses into typed replay with fallback', () {
    final replay = ReplayDto({
      'id': 1,
      'slug': 'news',
      'title': {'fr': 'Journal', 'en': 'News', 'ru': 'Новости'},
      'short_description': {'fr': 'Résumé'},
      'full_description': {'fr': 'Description'},
      'video_url': 'https://example.com/a.mp4',
      'video_type': 'mp4',
      'category_id': 'news',
      'category_name': {'fr': 'Journal'},
      'presenter': 'CHBP',
      'broadcast_date': '2026-08-02',
      'duration_seconds': 120,
      'tags': [],
    }).toDomain();
    expect(replay.title.resolve('ru'), 'Новости');
    expect(replay.categoryName.resolve('en'), 'Journal');
  });
  test('mock repository preserves Phase 1 catalogue', () async {
    final repo = MockReplayRepository();
    expect(await repo.getReplays(), hasLength(12));
    expect((await repo.search('Technology', 'en')).first.id, 'replay-2');
  });
  test('REST repository parses normalized envelope', () async {
    final client = ApiClient(
      const ApiConfig(baseUrl: 'https://api.example.com'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'message': 'ok',
            'data': [],
            'meta': {},
          }),
          200,
        ),
      ),
    );
    expect(await RestReplayRepository(client).getReplays(), isEmpty);
  });
  test(
    'VOD catalogue admits only declared hosted media from the site',
    () async {
      final hosted = {
        'id': 1,
        'slug': 'original',
        'title': 'Original',
        'source_type': 'SMARTDTM_HOSTED_REPLAY',
        'tenant_id': 1,
        'video_type': 'mp4',
        'video_url': 'https://eglisedtm.org/uploads/replays/1/original.mp4',
      };
      final client = ApiClient(
        const ApiConfig(baseUrl: 'https://api.example.com'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'success': true,
              'data': [
                hosted,
                {...hosted, 'id': 2, 'video_url': 'https://youtube.com/a.mp4'},
                {...hosted, 'id': 3, 'source_type': 'YOUTUBE_LIVE'},
                {...hosted, 'id': 4, 'video_type': 'hls'},
              ],
              'meta': {},
            }),
            200,
          ),
        ),
      );
      final videos = await RestReplayRepository(client).getReplays();
      expect(videos.map((video) => video.id), ['1']);
      client.close();
    },
  );
  test('REST server errors are typed', () async {
    final client = ApiClient(
      const ApiConfig(baseUrl: 'https://api.example.com'),
      client: MockClient((_) async => http.Response('{}', 503)),
    );
    expect(() => client.get('/home'), throwsA(isA<ServerException>()));
  });
  test('malformed JSON is typed', () async {
    final client = ApiClient(
      const ApiConfig(baseUrl: 'https://api.example.com'),
      client: MockClient((_) async => http.Response('not-json', 200)),
    );
    expect(() => client.get('/home'), throwsA(isA<InvalidResponseException>()));
  });
  test('replay completes only at ninety percent', () {
    const duration = Duration(seconds: 100);
    expect(
      PlaybackPolicy.isCompleted(const Duration(seconds: 89), duration),
      isFalse,
    );
    expect(
      PlaybackPolicy.isCompleted(const Duration(seconds: 90), duration),
      isTrue,
    );
  });
  test('environment switching selects distinct safe URLs', () {
    expect(
      ApiConfig.forEnvironment(AppEnvironment.mock).baseUrl,
      'mock://local',
    );
    expect(
      ApiConfig.forEnvironment(AppEnvironment.local).baseUrl,
      contains('10.0.2.2'),
    );
    expect(
      ApiConfig.forEnvironment(AppEnvironment.production).baseUrl,
      'https://eglisedtm.org/api/v1',
    );
  });
}
