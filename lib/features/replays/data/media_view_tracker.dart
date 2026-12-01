import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import '../../../core/config/environment.dart';

/// Reports one actual playback start. A retry with the same ID is idempotent.
class MediaViewTracker {
  static final Random _random = Random.secure();

  static Future<int?> record({required String kind, required String id}) async {
    if (kind != 'replay' && kind != 'live') return null;
    final mediaId = int.tryParse(id);
    if (mediaId == null || mediaId < 1) return null;
    final eventId = List<int>.generate(16, (_) => _random.nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    try {
      final response = await http.post(
        Uri.parse('${VodConfig.apiBaseUrl}/media/views'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'kind': kind, 'id': mediaId, 'event_id': eventId}),
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final result = jsonDecode(response.body);
      if (result is! Map || result['success'] != true) return null;
      return int.tryParse('${(result['data'] as Map?)?['view_count'] ?? ''}');
    } catch (_) {
      // Playback must remain available when analytics are offline.
      return null;
    }
  }
}
