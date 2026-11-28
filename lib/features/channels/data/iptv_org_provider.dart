import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/environment.dart';
import '../domain/channel.dart';
import 'm3u_parser.dart';

class IptvOrgReport {
  const IptvOrgReport({
    this.downloaded = 0,
    this.parsed = 0,
    this.httpsAccepted = 0,
    this.rejected = 0,
    this.finalChannels = 0,
  });
  final int downloaded, parsed, httpsAccepted, rejected, finalChannels;
}

class IptvOrgProvider {
  IptvOrgProvider(
    this.preferences, {
    http.Client? client,
    M3uParser parser = const M3uParser(),
    this.timeout = const Duration(seconds: 15),
    this.allowLegacyInProduction = false,
  }) : _client = client ?? http.Client(),
       _parser = parser;
  final SharedPreferences preferences;
  final http.Client _client;
  final M3uParser _parser;
  final Duration timeout;
  final bool allowLegacyInProduction;
  static const cdPlaylist = 'https://iptv-org.github.io/iptv/countries/cd.m3u';
  static const _international = [
    'https://iptv-org.github.io/iptv/languages/fra.m3u',
    'https://iptv-org.github.io/iptv/languages/eng.m3u',
    'https://iptv-org.github.io/iptv/languages/rus.m3u',
  ];
  static const _cacheKey = 'smartdtm.channels.iptv_org.v1';
  List<Channel>? _memory;
  IptvOrgReport lastReport = const IptvOrgReport();

  Future<List<Channel>> fetch({bool forceRefresh = false}) async {
    if (activeEnvironment == AppEnvironment.production &&
        !allowLegacyInProduction) {
      return const [];
    }
    if (!forceRefresh && _memory != null) return _memory!;
    final all = <Channel>[];
    var downloaded = 0, parsed = 0, accepted = 0, rejected = 0;
    try {
      final sources = <(String, String, int)>[
        (cdPlaylist, 'CD', 1000),
        ..._international.map((url) => (url, 'INT', 10)),
      ];
      final responses = await Future.wait(
        sources.map((source) async {
          _log('Downloading ${source.$2} playlist');
          try {
            return await _client
                .get(
                  Uri.parse(source.$1),
                  headers: const {
                    'Accept':
                        'audio/x-mpegurl,application/vnd.apple.mpegurl,text/plain',
                  },
                )
                .timeout(timeout);
          } catch (error) {
            _log('${source.$2} request error: $error');
            return null;
          }
        }),
      );
      for (var index = 0; index < sources.length; index++) {
        final source = sources[index];
        final response = responses[index];
        if (response == null) continue;
        _log(
          'HTTP ${response.statusCode} (${response.bodyBytes.length} bytes)',
        );
        if (response.statusCode != 200) continue;
        downloaded += response.bodyBytes.length;
        final entries = _parser.parse(
          utf8.decode(response.bodyBytes, allowMalformed: true),
        );
        parsed += entries.length;
        final valid = entries
            .where((entry) => Uri.tryParse(entry.url)?.scheme == 'https')
            .toList();
        accepted += valid.length;
        rejected += entries.length - valid.length;
        final limit = source.$3;
        all.addAll(valid.take(limit).map((entry) => _map(entry, source.$2)));
      }
      final merged = _deduplicate(all);
      lastReport = IptvOrgReport(
        downloaded: downloaded,
        parsed: parsed,
        httpsAccepted: accepted,
        rejected: rejected,
        finalChannels: merged.length,
      );
      _log(
        'Parsed: $parsed; HTTPS accepted: $accepted; Rejected: $rejected; Final channels: ${merged.length}',
      );
      _memory = merged;
      await preferences.setString(
        _cacheKey,
        jsonEncode(merged.map((item) => item.toJson()).toList()),
      );
      return merged;
    } catch (error) {
      _log('Request/parsing error: $error');
      final cached = _cached();
      if (cached.isNotEmpty) {
        _memory = cached;
        return cached;
      }
      rethrow;
    }
  }

  List<Channel> cached() => _memory ?? _cached();
  List<Channel> _cached() {
    final raw = preferences.getString(_cacheKey);
    if (raw == null) return const [];
    try {
      final data = jsonDecode(raw);
      return data is List
          ? data
                .whereType<Map>()
                .map((row) => Channel.fromJson(row.cast<String, dynamic>()))
                .toList()
          : const [];
    } catch (_) {
      return const [];
    }
  }

  Channel _map(M3uEntry entry, String? country) {
    final externalId = (entry.tvgId?.isNotEmpty == true
        ? entry.tvgId!
        : entry.tvgName?.isNotEmpty == true
        ? entry.tvgName!
        : entry.name);
    final key = 'iptv_org:$externalId';
    return Channel(
      id: -_fnv1a(key),
      name: entry.name,
      slug: 'iptv-org-${_slug(externalId)}',
      streamUrl: entry.url,
      status: 'online',
      logoUrl: _https(entry.logoUrl),
      streamType: 'hls',
      sourceType: 'external_public',
      provider: 'iptv_org',
      externalId: externalId,
      countryCode: country,
      category: entry.groupTitle,
      categoryName: entry.groupTitle,
    );
  }

  List<Channel> _deduplicate(List<Channel> rows) {
    final seen = <String>{};
    return rows
        .where(
          (row) => seen.add(
            '${row.externalId?.toLowerCase()}|${row.streamUrl.toLowerCase()}',
          ),
        )
        .toList(growable: false);
  }

  static int _fnv1a(String value) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(value)) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  static String _slug(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  static String? _https(String? value) {
    final uri = Uri.tryParse(value ?? '');
    return uri?.scheme == 'https' ? value : null;
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('[IPTV-ORG] $message');
  }

  void close() => _client.close();
}
