import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../../../core/config/environment.dart';

class YoutubePage {
  const YoutubePage(this.items, this.meta);
  final List<Map<String, dynamic>> items;
  final Map<String, dynamic> meta;
  bool get hasMore => meta['has_more'] == true;
  bool get stale =>
      meta['stale'] == true ||
      meta['sync_state'] == 'degraded' ||
      meta['sync_state'] == 'stale' ||
      meta['api_enabled'] == false;
}

/// Only the configured SmartDTM PHP API is contacted here, never the Data API.
class YoutubeRepository {
  YoutubeRepository(this.baseUrl, {http.Client? client})
    : _client = client ?? http.Client();
  final String baseUrl;
  final http.Client _client;

  Future<YoutubePage> list(
    String resource, {
    Map<String, String>? query,
  }) async {
    final envelope = await _get(resource, query);
    final data = envelope['data'];
    if (data is! List) throw const FormatException('Invalid catalogue');
    return YoutubePage(
      data.map((v) => Map<String, dynamic>.from(v as Map)).toList(),
      Map<String, dynamic>.from(envelope['meta'] as Map? ?? {}),
    );
  }

  Future<Map<String, dynamic>> video(String id) async {
    if (!RegExp(r'^\d+$').hasMatch(id)) {
      throw const FormatException('Invalid video identity');
    }
    final envelope = await _get('/videos/$id', null);
    final video = Map<String, dynamic>.from(envelope['data'] as Map);
    if (!{'live', 'upcoming'}.contains(video['broadcast_type']) ||
        video['stale'] == true) {
      throw StateError('Ce direct n’est plus disponible.');
    }
    return video;
  }

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String>? query,
  ) async {
    if (baseUrl.isEmpty) {
      throw StateError(
        'Configurez le serveur SmartDTM pour accéder au catalogue.',
      );
    }
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final endpoint = path.split('/').where((part) => part.isNotEmpty).first;
    debugPrint('[SMARTDTM_YOUTUBE] ${endpoint}_request_started');
    int? status;
    try {
      final result = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 20));
      status = result.statusCode;
      if (result.statusCode != 200) {
        throw Exception('Catalogue indisponible');
      }
      final value = jsonDecode(utf8.decode(result.bodyBytes));
      if (value is! Map<String, dynamic> || value['success'] != true) {
        throw const FormatException('Invalid API envelope');
      }
      return value;
    } catch (error) {
      debugPrint(
        '[SMARTDTM_YOUTUBE] request_failed endpoint=$endpoint http_status=${status ?? 'none'} error_type=${error.runtimeType}',
      );
      rethrow;
    }
  }

  void close() => _client.close();
}

final youtubeRepositoryProvider = Provider<YoutubeRepository>((ref) {
  const override = String.fromEnvironment('SMARTDTM_YOUTUBE_API_BASE_URL');
  final existing = ApiConfig.forEnvironment(activeEnvironment).baseUrl;
  final base = override.isNotEmpty
      ? override
      : existing.replaceFirst(RegExp(r'/api/v1/?$'), '/api/youtube');
  final repo = YoutubeRepository(base);
  ref.onDispose(repo.close);
  return repo;
});

String youtubeStateLabel(Map<String, dynamic> video) {
  if (video['stale'] == true &&
      ['live', 'upcoming', 'unknown'].contains(video['broadcast_type'])) {
    return 'État à confirmer';
  }
  return switch (video['broadcast_type']) {
    'live' => 'En direct',
    'upcoming' => 'À venir',
    'completed' => 'Rediffusion',
    'video' => 'Vidéo',
    'unavailable' => 'Indisponible',
    _ => 'État à confirmer',
  };
}
