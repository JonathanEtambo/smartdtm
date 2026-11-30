import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class GuestMediaAccess {
  static final http.Client _client = http.Client();
  static Future<String> grant(Uri stream, {required bool download}) async {
    if (stream.scheme != 'https' ||
        !RegExp(r'^/api/v1/media/replays/\d+/stream$').hasMatch(stream.path)) {
      throw const FormatException('Adresse vidéo SmartDTM invalide.');
    }
    final endpoint = stream.replace(path: stream.path.replaceFirst(RegExp(r'/stream$'), '/guest-access'));
    final response = await _client.post(endpoint,
      headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
      body: jsonEncode({'action': download ? 'download' : 'stream'}),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw StateError('Accès vidéo refusé (HTTP ${response.statusCode}).');
    final envelope = jsonDecode(response.body) as Map<String, dynamic>;
    final token = (envelope['data'] as Map<String, dynamic>?)?['access_token'];
    if (token is! String || !RegExp(r'^[a-f0-9]{106}$').hasMatch(token)) {
      throw const FormatException('Autorisation vidéo invalide.');
    }
    return token;
  }
}

class GuestOfflineProfile {
  static Future<String>? _profile;
  static Future<String> get id => _profile ??= _load();
  static Future<void> rememberTenant(int tenant) async {
    if (tenant < 1) return;
    const storage = FlutterSecureStorage();
    await storage.write(key: 'smartdtm.guest.offline.tenant', value: '$tenant');
  }
  static Future<int?> get tenant async {
    const storage = FlutterSecureStorage();
    return int.tryParse(await storage.read(key: 'smartdtm.guest.offline.tenant') ?? '');
  }
  static Future<String> _load() async {
    const storage = FlutterSecureStorage();
    var id = await storage.read(key: 'smartdtm.guest.offline.id');
    if (id == null || !RegExp(r'^[a-f0-9]{64}$').hasMatch(id)) {
      final random = Random.secure();
      id = List<int>.generate(32, (_) => random.nextInt(256))
          .map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
      await storage.write(key: 'smartdtm.guest.offline.id', value: id);
    }
    return 'guest:$id';
  }
}
