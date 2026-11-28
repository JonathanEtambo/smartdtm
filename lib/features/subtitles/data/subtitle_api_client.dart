import 'dart:convert';
import 'package:http/http.dart' as http;

class SubtitleApiClient {
  SubtitleApiClient(this.baseUrl, {http.Client? client})
    : _client = client ?? http.Client();
  final String baseUrl;
  final http.Client _client;
  Future<void> start(
    String channelId,
    String streamUrl,
    String sourceLanguage,
  ) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/api/v1/subtitles/start'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({
            'channel_id': channelId,
            'stream_url': streamUrl,
            'source_language': sourceLanguage,
            'target_languages': ['fr', 'en', 'ru'],
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('Subtitle engine HTTP ${response.statusCode}');
    }
  }

  Future<void> stop(String channelId) async {
    await _client
        .post(
          Uri.parse('$baseUrl/api/v1/subtitles/stop'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({'channel_id': channelId}),
        )
        .timeout(const Duration(seconds: 5));
  }

  void close() => _client.close();
}
