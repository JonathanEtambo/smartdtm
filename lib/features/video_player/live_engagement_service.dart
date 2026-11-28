import 'dart:math';
import '../../core/config/environment.dart';
import '../../core/network/api_client.dart';

class CaptionLanguage {
  const CaptionLanguage(this.code, this.label);
  final String code;
  final String label;
}

class LiveCue {
  const LiveCue(this.text, this.startsAt, this.endsAt);
  final String text;
  final DateTime startsAt, endsAt;
}

class ViewerSession {
  const ViewerSession(this.token, this.activeViewers);
  final String token;
  final int activeViewers;
}

class LiveEngagementService {
  LiveEngagementService()
    : _client = ApiClient(ApiConfig.forEnvironment(activeEnvironment));
  final ApiClient _client;

  Future<List<CaptionLanguage>> languages(String slug) async {
    final response = await _client.get('/channels/$slug/captions');
    final data = (response.data as Map).cast<String, dynamic>();
    return ((data['available_languages'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => CaptionLanguage('${e['code']}', '${e['label']}'))
        .toList(growable: false);
  }

  Future<LiveCue?> cue(String slug, String language) async {
    final response = await _client.get('/channels/$slug/captions/$language');
    final data = (response.data as Map).cast<String, dynamic>();
    final cue = data['cue'];
    if (cue is! Map) return null;
    final value = cue.cast<String, dynamic>();
    return LiveCue(
      '${value['text']}',
      DateTime.parse('${value['starts_at']}'),
      DateTime.parse('${value['ends_at']}'),
    );
  }

  Future<ViewerSession> join(int channelId, String slug) async {
    final response = await _client.post(
      '/live-viewers/join',
      body: {
        'channel_id': channelId,
        'channel_slug': slug,
        'session_id': _uuid(),
        'platform': 'android',
        'app_version': '1.0.0',
      },
    );
    final data = (response.data as Map).cast<String, dynamic>();
    return ViewerSession(
      '${data['viewer_session_token']}',
      (data['active_viewers'] as num?)?.toInt() ?? 0,
    );
  }

  Future<int> heartbeat(
    String token,
    int channelId,
    String state,
    String? language,
  ) async {
    final response = await _client.post(
      '/live-viewers/heartbeat',
      body: {
        'viewer_session_token': token,
        'channel_id': channelId,
        'playback_state': state,
        'subtitle_language': language,
      },
    );
    return (((response.data as Map)['active_viewers']) as num?)?.toInt() ?? 0;
  }

  Future<void> leave(String token) async => _client.post(
    '/live-viewers/leave',
    body: {'viewer_session_token': token},
  );
  void close() => _client.close();

  String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final h = bytes.map((e) => e.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}
