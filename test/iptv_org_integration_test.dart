import 'package:chbp_connect/core/config/environment.dart';
import 'package:chbp_connect/core/network/api_client.dart';
import 'package:chbp_connect/features/channels/data/channel_repository.dart';
import 'package:chbp_connect/features/channels/data/iptv_org_provider.dart';
import 'package:chbp_connect/features/channels/data/m3u_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const playlist = '''#EXTM3U
#EXTINF:-1 tvg-id="CongoTV.cd" tvg-name="Congo TV" tvg-logo="https://img.example/logo.png" group-title="General",Congo TV
https://cdn.example/live.m3u8
#EXTINF:-1 tvg-id="Unsafe.cd",Unsafe
http://cdn.example/unsafe.m3u8
''';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('production IPTV provider never downloads without explicit test opt-in', () async {
    final prefs = await SharedPreferences.getInstance();
    var calls = 0;
    final provider = IptvOrgProvider(
      prefs,
      client: MockClient((_) async {
        calls++;
        return http.Response(playlist, 200);
      }),
    );
    expect(await provider.fetch(), isEmpty);
    expect(calls, 0);
  });

  test('M3uParserTest parses valid and incomplete EXTINF safely', () {
    final rows = const M3uParser().parse('$playlist#EXTINF:-1,Incomplete\n');
    expect(rows, hasLength(2));
    expect(rows.first.tvgId, 'CongoTV.cd');
    expect(const M3uParser().parse(''), isEmpty);
  });

  test('IptvOrgProviderTest accepts HTTPS, rejects HTTP and caches', () async {
    var calls = 0;
    final prefs = await SharedPreferences.getInstance();
    final provider = IptvOrgProvider(
      prefs,
      allowLegacyInProduction: true,
      client: MockClient((_) async {
        calls++;
        return http.Response(playlist, 200);
      }),
    );
    final channels = await provider.fetch();
    expect(channels, isNotEmpty);
    expect(channels.every((c) => c.streamUrl.startsWith('https://')), isTrue);
    expect(channels.first.stableId, 'iptv_org:CongoTV.cd');
    await provider.fetch();
    expect(calls, 4); // four playlists once; second call uses memory
  });

  test(
    'ExternalChannelMapperTest produces stable non-positive numeric id',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final provider = IptvOrgProvider(
        prefs,
        allowLegacyInProduction: true,
        client: MockClient((_) async => http.Response(playlist, 200)),
      );
      final first = (await provider.fetch()).first;
      expect(first.id, isNegative);
      expect(first.provider, 'iptv_org');
      expect(first.countryCode, 'CD');
    },
  );

  test('MergedChannelRepositoryTest keeps IPTV when backend fails', () async {
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      const ApiConfig(baseUrl: 'https://api.example'),
      client: MockClient((_) async => http.Response('{}', 503)),
    );
    final iptv = IptvOrgProvider(
      prefs,
      allowLegacyInProduction: true,
      client: MockClient((_) async => http.Response(playlist, 200)),
    );
    final feed = await ChannelRepository(
      prefs,
      client: api,
      iptvOrgProvider: iptv,
      enableExternalPublicChannels: true,
    ).fetchFeed();
    expect(feed.channels, isNotEmpty);
    expect(feed.channels.every((c) => c.provider == 'iptv_org'), isTrue);
  });

  test('disabled IPTV does not return channels from the old cache', () async {
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      const ApiConfig(baseUrl: 'https://api.example'),
      client: MockClient((_) async => http.Response('{}', 503)),
    );
    final iptv = IptvOrgProvider(
      prefs,
      allowLegacyInProduction: true,
      client: MockClient((_) async => http.Response(playlist, 200)),
    );
    final enabled = ChannelRepository(
      prefs,
      client: api,
      iptvOrgProvider: iptv,
      enableExternalPublicChannels: true,
    );
    expect((await enabled.fetchFeed()).channels, isNotEmpty);

    final disabled = ChannelRepository(
      prefs,
      client: api,
      iptvOrgProvider: iptv,
      enableExternalPublicChannels: false,
    );
    expect((await disabled.fetchFeed()).channels, isEmpty);
    await expectLater(
      disabled.fetchDetail('iptv-org-congo-tv'),
      throwsStateError,
    );
  });

  test('MergedChannelRepositoryTest keeps backend when IPTV fails', () async {
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      const ApiConfig(baseUrl: 'https://api.example'),
      client: MockClient((request) async {
        final data = request.url.path.endsWith('/channels')
            ? '[{"id":1,"name":"CHBP TV","slug":"chbp-tv","stream_url":"https://chbp.example/live.m3u8","status":"online"}]'
            : '[]';
        return http.Response('{"success":true,"data":$data}', 200);
      }),
    );
    final iptv = IptvOrgProvider(
      prefs,
      allowLegacyInProduction: true,
      client: MockClient((_) async => http.Response('error', 503)),
    );
    final feed = await ChannelRepository(
      prefs,
      client: api,
      iptvOrgProvider: iptv,
      enableExternalPublicChannels: true,
    ).fetchFeed();
    expect(feed.channels.single.name, 'CHBP TV');
  });
}
