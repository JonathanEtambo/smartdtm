import 'dart:convert';

import 'package:chbp_connect/core/config/environment.dart';
import 'package:chbp_connect/core/network/api_client.dart';
import 'package:chbp_connect/core/network/media_url_resolver.dart';
import 'package:chbp_connect/features/channels/data/channel_repository.dart';
import 'package:chbp_connect/features/channels/domain/channel.dart';
import 'package:chbp_connect/features/replays/data/replay_dto.dart';
import 'package:chbp_connect/features/replays/domain/media_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('MediaMTX Quick Tunnel HLS bypasses the cookie redirect safely', () {
    expect(
      MediaUrlResolver.normalize(
        'https://example.trycloudflare.com/live/TV/index.m3u8',
      ),
      'https://example.trycloudflare.com/live/TV/index.m3u8?cookieCheck=1',
    );
  });
  const config = ApiConfig(baseUrl: 'https://live.fermekilo6.com/api/v1');

  test(
    'Channel.fromJson tolerates missing optional fields and unknown status',
    () {
      final channel = Channel.fromJson({
        'id': 4,
        'slug': 'culture',
        'status': 'new',
      });
      expect(channel.name, 'culture');
      expect(channel.logoUrl, isNull);
      expect(channel.currentProgram, isNull);
      expect(channel.isLive, isFalse);
    },
  );

  test(
    'Channel.fromJson reads programs and API stream URL without rebuilding it',
    () {
      final channel = Channel.fromJson({
        'id': 1,
        'slug': 'chbp-tv',
        'name': 'CHBP TV',
        'status': 'live',
        'stream_url': 'https://stream.example.com/custom/live.m3u8',
        'current_program': {
          'id': 8,
          'channel_id': 1,
          'title': 'Journal',
          'start_at': '2026-08-04T18:00:00+01:00',
          'end_at': '2026-08-04T19:00:00+01:00',
        },
      });
      expect(channel.streamUrl, 'https://stream.example.com/custom/live.m3u8');
      expect(channel.currentProgram?.title.resolve('fr'), 'Journal');
      expect(channel.isLive, isTrue);
    },
  );

  test('relative uploaded replay URL resolves against public backend', () {
    expect(
      MediaUrlResolver.normalize('/uploads/replays/test.mp4', config: config),
      'https://live.fermekilo6.com/uploads/replays/test.mp4',
    );
  });

  test(
    'ReplayDto distinguishes MP4 and HLS and accepts scalar translations',
    () {
      final mp4 = ReplayDto({
        'id': 1,
        'title': 'Émission',
        'video_url': '/uploads/replays/test.mp4',
        'video_type': 'mp4',
      }).toDomain();
      final hls = ReplayDto({
        'id': 2,
        'title': 'Direct archivé',
        'video_url': 'https://stream.example.com/archive/index.m3u8',
        'video_type': 'hls',
      }).toDomain();
      expect(mp4.videoType, VideoType.mp4);
      expect(hls.videoType, VideoType.hls);
      expect(mp4.title.resolve('en'), 'Émission');
    },
  );

  test('channel repository merges current and upcoming programs', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final client = ApiClient(
      config,
      client: MockClient((request) async {
        Object data;
        if (request.url.path.endsWith('/channels')) {
          data = [
            {
              'id': 1,
              'slug': 'chbp-tv',
              'name': 'CHBP TV',
              'status': 'live',
              'stream_url': 'https://stream.example.com/chbp-tv/index.m3u8',
            },
          ];
        } else if (request.url.path.endsWith('/programs/current')) {
          data = [
            {'id': 2, 'channel_id': 1, 'title': 'Journal'},
          ];
        } else {
          data = [
            {'id': 3, 'channel_id': 1, 'title': 'Magazine'},
          ];
        }
        return http.Response(
          jsonEncode({'success': true, 'data': data, 'meta': {}}),
          200,
        );
      }),
    );
    final feed = await ChannelRepository(
      preferences,
      client: client,
      enableExternalPublicChannels: false,
    ).fetchFeed();
    expect(feed.isStale, isFalse);
    expect(feed.channels.single.currentProgram?.title.resolve('fr'), 'Journal');
    expect(feed.channels.single.nextProgram?.title.resolve('fr'), 'Magazine');
  });

  test(
    'cached channel is never presented as live after network failure',
    () async {
      SharedPreferences.setMockInitialValues({
        'smartdtm.channels.cache.v1': jsonEncode([
          {
            'id': 1,
            'slug': 'chbp-tv',
            'name': 'CHBP TV',
            'status': 'live',
            'stream_url': 'https://stream.example.com/chbp-tv/index.m3u8',
          },
        ]),
      });
      final preferences = await SharedPreferences.getInstance();
      final client = ApiClient(
        config,
        client: MockClient((_) async => http.Response('{}', 503)),
      );
      final feed = await ChannelRepository(
        preferences,
        client: client,
        enableExternalPublicChannels: false,
      ).fetchFeed();
      expect(feed.isStale, isTrue);
      expect(feed.channels.single.isLive, isFalse);
    },
  );
}
