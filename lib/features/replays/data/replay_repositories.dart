import '../../../../core/network/api_client.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'mock_data.dart';
import 'replay_dto.dart';
import 'hosted_media_url.dart';
import '../domain/media_models.dart';
import '../domain/replay_repository.dart';

class MockReplayRepository implements ReplayRepository {
  @override
  Future<List<Replay>> getReplays() async => List.unmodifiable(replays);
  @override
  Future<Replay> getReplay(String id) async =>
      replays.firstWhere((e) => e.id == id);
  @override
  Future<List<Replay>> search(String query, String language) async =>
      searchReplays(query, language);
}

bool isVerifiedHostedReplay(Map<String, dynamic> row) {
  return HostedMediaUrl.isReplay(row);
}

class RestReplayRepository implements ReplayRepository {
  RestReplayRepository(this.client, {this.preferences});
  final ApiClient client;
  final SharedPreferences? preferences;
  static const _cacheKey = 'smartdtm.replays.cache.v1';

  @override
  Future<List<Replay>> getReplays() async {
    final rows = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (var page = 1; page <= 1000; page++) {
      final r = await client.get(
        '/replays',
        query: {'language': 'fr', 'per_page': '100', 'page': '$page'},
      );
      if (r.data is! List) throw const FormatException('Invalid VOD catalogue');
      final batch = (r.data as List)
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
      for (final row in batch) {
        if (seen.add('${row['id']}')) rows.add(row);
      }
      if (batch.length < 100) break;
      if (page == 1000) {
        throw const FormatException('VOD catalogue pagination limit reached');
      }
    }
    final hosted = rows.where(isVerifiedHostedReplay).toList();
    if (rows.isNotEmpty && hosted.isEmpty) {
      throw const FormatException('VOD catalogue contains no hosted media');
    }
    await preferences?.setString(_cacheKey, jsonEncode(hosted));
    return hosted.map((e) => ReplayDto(e).toDomain()).toList();
  }

  @override
  Future<Replay> getReplay(String id) async {
    final r = await client.get('/replays/$id');
    final row = (r.data as Map).cast<String, dynamic>();
    if (!isVerifiedHostedReplay(row)) {
      throw const FormatException('Unverified hosted media');
    }
    return ReplayDto(row).toDomain();
  }

  @override
  Future<List<Replay>> search(String query, String language) async {
    final r = await client.get(
      '/replays',
      query: {'q': query, 'language': language},
    );
    return ((r.data as List?) ?? const [])
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .where(isVerifiedHostedReplay)
        .map((e) => ReplayDto(e).toDomain())
        .toList();
  }
}
