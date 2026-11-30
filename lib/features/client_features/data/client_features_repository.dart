import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../../core/config/environment.dart';

class ClientFeaturesRepository {
  ClientFeaturesRepository(this.baseUrl, {http.Client? client})
    : _client = client ?? http.Client();
  final String baseUrl;
  final http.Client _client;

  Future<dynamic> _request(
    String path,
    int tenant, {
    Map<String, dynamic>? body,
    String? bearer,
  }) async {
    if (baseUrl.isEmpty) {
      throw StateError(
        'Configurez le serveur SmartDTM pour accéder à ce service.',
      );
    }
    // The dedicated SmartDTM server resolves its church from its own config.
    final uri = Uri.parse('$baseUrl$path');
    final response =
        await (body == null
                ? _client.get(uri, headers: {'Accept': 'application/json'})
                : _client.post(
                    uri,
                    headers: {
                      'Accept': 'application/json',
                      'Content-Type': 'application/json; charset=utf-8',
                      if (bearer != null) 'Authorization': 'Bearer $bearer',
                    },
                    body: jsonEncode(body),
                  ))
            .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('Service indisponible (${response.statusCode})');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map || decoded['success'] != true) {
      throw const FormatException('Réponse invalide');
    }
    return decoded['data'];
  }

  Future<List<Map<String, dynamic>>> _list(String path, int tenant) async {
    final data = await _request(path, tenant);
    if (data is! List) throw const FormatException('Liste invalide');
    return data.map((item) {
      final row = Map<String, dynamic>.from(item as Map);
      final image = row['image_url'];
      if (image is String && image.startsWith('/')) {
        row['image_url'] = '${Uri.parse(baseUrl).origin}$image';
      }
      return row;
    }).toList();
  }

  Future<List<Map<String, dynamic>>> announcements(int tenant) =>
      _list('/announcements', tenant);
  Future<List<Map<String, dynamic>>> playlists(int tenant) =>
      _list('/playlists', tenant);
  Future<List<Map<String, dynamic>>> playlistVideos(int tenant, int id) =>
      _list('/playlists/$id/videos', tenant);
  Future<Map<String, dynamic>> contact(int tenant) async {
    final row = Map<String, dynamic>.from(
      await _request('/church-contact', tenant) as Map,
    );
    final logo = row['logo'];
    if (logo is String && logo.startsWith('/')) {
      row['logo'] = '${Uri.parse(baseUrl).origin}$logo';
    }
    return row;
  }

  Future<Map<String, dynamic>> donationMethods(int tenant) async =>
      Map<String, dynamic>.from(
        await _request('/donation-methods', tenant) as Map,
      );
  Future<void> sendPrayer(int tenant, Map<String, dynamic> data, {required String bearer}) async {
    await _request('/prayer-requests', tenant, body: data, bearer: bearer);
  }

  void close() => _client.close();
}

final clientFeaturesRepositoryProvider = Provider<ClientFeaturesRepository>((
  ref,
) {
  final base = ApiConfig.forEnvironment(activeEnvironment).baseUrl;
  final repo = ClientFeaturesRepository(base);
  ref.onDispose(repo.close);
  return repo;
});
