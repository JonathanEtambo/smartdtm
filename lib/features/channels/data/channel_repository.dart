import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/environment.dart';
import '../../../core/network/api_client.dart';
import '../../replays/domain/media_models.dart';
import '../domain/channel.dart';
import 'iptv_org_provider.dart';

class ChannelFeed {
  const ChannelFeed(this.channels, {this.isStale = false});
  final List<Channel> channels;
  final bool isStale;
}

class ChannelRepository {
  ChannelRepository(
    this.preferences, {
    ApiClient? client,
    IptvOrgProvider? iptvOrgProvider,
    bool enableExternalPublicChannels = false,
  }) : _client =
           client ?? ApiClient(ApiConfig.forEnvironment(activeEnvironment)),
       _iptvOrg = iptvOrgProvider ?? IptvOrgProvider(preferences),
       _enableExternal = enableExternalPublicChannels;
  final SharedPreferences preferences;
  final ApiClient _client;
  final IptvOrgProvider _iptvOrg;
  final bool _enableExternal;
  static const _cacheKey = 'smartdtm.channels.cache.v1';

  Future<List<Channel>> fetch() async => (await fetchFeed()).channels;

  Future<ChannelFeed> fetchFeed({bool forceRefresh = false}) async {
    final results = await Future.wait([
      _backendChannels()
          .then<Object>((value) => value)
          .catchError((_) => <Channel>[]),
      _enableExternal
          ? _iptvOrg
                .fetch(forceRefresh: forceRefresh)
                .then<Object>((value) => value)
                .catchError((_) => <Channel>[])
          : Future<Object>.value(<Channel>[]),
    ]);
    final backend = results[0] as List<Channel>;
    final external = results[1] as List<Channel>;
    final channels = _merge(backend, external);
    if (channels.isNotEmpty) {
      await preferences.setString(
        _cacheKey,
        jsonEncode(channels.map((channel) => channel.toJson()).toList()),
      );
      return ChannelFeed(channels);
    }
    final raw = preferences.getString(_cacheKey);
    if (raw == null) return const ChannelFeed([], isStale: true);
    final cached = _rows(jsonDecode(raw))
        .map(Channel.fromJson)
        .where((channel) =>
            _enableExternal ||
            (channel.provider != 'iptv_org' &&
                !channel.slug.startsWith('iptv-org-')))
        .map(
          (channel) =>
              Channel.fromJson({...channel.toJson(), 'status': 'unknown'}),
        )
        .toList(growable: false);
    return ChannelFeed(cached, isStale: true);
  }

  Future<List<Channel>> _backendChannels() async {
    final responses = await Future.wait([
      _client.get('/channels'),
      _client.get('/programs/current'),
      _client.get('/programs/upcoming'),
    ]);
    final current = _programs(responses[1].data);
    final upcoming = _programs(responses[2].data);
    return _rows(responses[0].data)
        .map(Channel.fromJson)
        .where((channel) => channel.isVisible)
        .map(
          (channel) => channel.copyWith(
            currentProgram: _forChannel(current, channel.id),
            nextProgram: _forChannel(upcoming, channel.id),
          ),
        )
        .toList(growable: false);
  }

  Future<Channel> fetchDetail(String slug) async {
    if (slug.startsWith('iptv-org-')) {
      if (!_enableExternal) throw StateError('IPTV channel disabled');
      for (final channel in _iptvOrg.cached()) {
        if (channel.slug == slug) return channel;
      }
      for (final channel in await _iptvOrg.fetch()) {
        if (channel.slug == slug) return channel;
      }
      throw StateError('IPTV-org channel not found');
    }
    final details = await _client.get('/channels/${Uri.encodeComponent(slug)}');
    final schedule = await _client.get(
      '/channels/${Uri.encodeComponent(slug)}/schedule',
    );
    final channel = Channel.fromJson(
      (details.data as Map).cast<String, dynamic>(),
    );
    final programs = _programs(schedule.data);
    final now = DateTime.now();
    Program? current;
    Program? next;
    for (final program in programs) {
      if (!now.isBefore(program.start) && now.isBefore(program.end)) {
        current = program;
      } else if (program.start.isAfter(now) &&
          (next == null || program.start.isBefore(next.start))) {
        next = program;
      }
    }
    return channel.copyWith(currentProgram: current, nextProgram: next);
  }

  static List<Channel> _merge(List<Channel> backend, List<Channel> external) {
    final result = <Channel>[...backend];
    final ids = backend
        .map((c) => c.externalId?.toLowerCase())
        .whereType<String>()
        .toSet();
    final urls = backend.map((c) => c.streamUrl.toLowerCase()).toSet();
    final names = backend.map((c) => _normalized(c.name)).toSet();
    for (final channel in external) {
      if ((channel.externalId != null &&
              ids.contains(channel.externalId!.toLowerCase())) ||
          urls.contains(channel.streamUrl.toLowerCase()) ||
          names.contains(_normalized(channel.name))) {
        continue;
      }
      result.add(channel);
      if (channel.externalId != null) {
        ids.add(channel.externalId!.toLowerCase());
      }
      urls.add(channel.streamUrl.toLowerCase());
      names.add(_normalized(channel.name));
    }
    return result;
  }

  static String _normalized(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  void close() {
    _client.close();
    _iptvOrg.close();
  }

  static List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map((row) => row.cast<String, dynamic>())
            .toList()
      : const [];
  static List<Program> _programs(Object? value) =>
      _rows(value).map(Program.fromJson).toList();
  static Program? _forChannel(List<Program> rows, int channelId) {
    for (final row in rows) {
      if (row.channelId == channelId) return row;
    }
    return null;
  }
}
