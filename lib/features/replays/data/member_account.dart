import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:file_selector/file_selector.dart';
import '../../../../core/config/environment.dart';

final memberAccountProvider = Provider<MemberAccount>((ref) {
  final account = MemberAccount();
  ref.onDispose(account.dispose);
  account.restore();
  return account;
});

class MemberAccountFailure implements Exception {
  const MemberAccountFailure(this.message, {this.httpStatus, this.serverCode, this.requestId});
  final String message;
  final int? httpStatus;
  final String? serverCode;
  final String? requestId;
  @override
  String toString() => message;
}

class MemberAccount extends ChangeNotifier {
  MemberAccount({FlutterSecureStorage? storage, http.Client? client, String? apiBaseUrl})
      : _storage = storage ?? const FlutterSecureStorage(),
        _client = client ?? http.Client(),
        _apiBaseUrl = apiBaseUrl ?? VodConfig.apiBaseUrl;
  final FlutterSecureStorage _storage;
  final http.Client _client;
  final String _apiBaseUrl;
  String? _token;
  String? _memberId;
  String? _email;
  String? _displayName;
  String? _photoUrl;
  bool _canPublishThoughts = false;
  String? _thoughtsRole;
  int? _tenantId;
  DateTime? _expires;
  bool _loading = false;
  Future<void>? _restoreFuture;
  String? get token => _expires?.isAfter(DateTime.now().toUtc()) == true ? _token : null;
  String? get memberId => token == null ? null : _memberId;
  String? get email => token == null ? null : _email;
  String? get displayName => token == null ? null : _displayName;
  String? get photoUrl => token == null ? null : _photoUrl;
  bool get canPublishThoughts => token != null && _canPublishThoughts;
  String? get thoughtsRole => token == null ? null : _thoughtsRole;
  int? get tenantId => token == null ? null : _tenantId;
  String? get offlineMemberId => _memberId;
  int? get offlineTenantId => _tenantId;
  bool get loading => _loading;
  bool get signedIn => token != null;

  Future<void> restore() => _restoreFuture ??= _restore();

  Future<void> _restore() async {
    try {
      final values = await Future.wait([
        _storage.read(key: 'smartdtm.member.token'),
        _storage.read(key: 'smartdtm.member.id'),
        _storage.read(key: 'smartdtm.member.expires'),
        _storage.read(key: 'smartdtm.member.tenant'),
        _storage.read(key: 'smartdtm.member.email'),
        _storage.read(key: 'smartdtm.member.name'),
        _storage.read(key: 'smartdtm.member.photo'),
      ]);
      _token = values[0];_memberId = values[1];_expires = DateTime.tryParse(values[2] ?? '');
      _tenantId = int.tryParse(values[3] ?? '');
      _email = values[4]; _displayName = values[5]; _photoUrl=values[6];
      if (_tenantId == null || _tenantId! < 1) { _token = null; _memberId = null; _tenantId = null; }
      if (token != null) {
        try { await refreshProfile(); } catch (_) { /* Keep local downloads available offline. */ }
      }
    } catch (_) { _token = null; _memberId = null; _tenantId = null; _expires = null; }
    notifyListeners();
  }

  Future<void> signIn(String email, String password, {bool register = false, String? displayName}) async {
    await restore();
    final base = Uri.tryParse(_apiBaseUrl);
    if (base == null || base.scheme != 'https' || base.host.isEmpty) {
      throw const MemberAccountFailure('URL API SmartDTM absente. Relancez l’application avec les cinq URL de production.');
    }
    _loading = true;notifyListeners();
    try {
      late final http.Response response;
      try { response = await _client.post(
        Uri.parse('$_apiBaseUrl/member/${register ? 'register' : 'login'}'),
        headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: jsonEncode({'email': email.trim(), 'password': password,
          if (register) 'display_name': displayName?.trim() ?? ''}),
      ).timeout(const Duration(seconds: 20)); }
      on TimeoutException { throw const MemberAccountFailure('Le serveur SmartDTM ne répond pas dans le délai prévu.'); }
      on SocketException { throw const MemberAccountFailure('Serveur SmartDTM inaccessible. Vérifiez la connexion et l’URL API.'); }
      on HandshakeException { throw const MemberAccountFailure('Connexion HTTPS au serveur SmartDTM refusée.'); }
      on http.ClientException { throw const MemberAccountFailure('Connexion au serveur SmartDTM interrompue. Vérifiez votre réseau.'); }
      if (response.statusCode != 200 && response.statusCode != 201) {
        String? code;
        try {
          final body = jsonDecode(response.body);
          if (body is Map && body['error'] is Map) code = body['error']['code'] as String?;
        } catch (_) { /* The host may return an HTML error page. */ }
        final message = switch (code) {
          'RATE_LIMITED' => 'Trop d’essais. Réessayez plus tard.',
          'VALIDATION_ERROR' => 'Vérifiez le nom, l’e-mail et le mot de passe (12 caractères minimum).',
          'AUTH_FAILED' => register
              ? 'Inscription refusée. Si ce compte existe déjà, choisissez « Se connecter ».'
              : 'E-mail ou mot de passe incorrect.',
          'CHURCH_NOT_CONFIGURED' => 'L’église SmartDTM n’est pas configurée sur le serveur.',
          'MEMBER_SCHEMA_NOT_READY' => 'Les tables My DTM du serveur ne sont pas prêtes. Vérifiez les migrations 019/020.',
          'DATABASE_UNAVAILABLE' => 'La base SmartDTM est indisponible.',
          _ => switch (response.statusCode) {
            404 => 'API My DTM absente du serveur (HTTP 404). Le backend doit être déployé.',
            403 => 'Envoi refusé par le serveur (HTTP 403). Vérifiez les journaux de sécurité Hostinger.',
            429 => 'Trop d’essais. Réessayez plus tard.',
            500 => 'Erreur du serveur SmartDTM (HTTP 500). Vérifiez les journaux PHP et les migrations 019/020.',
            503 => 'Service My DTM indisponible (HTTP 503). Vérifiez la configuration du serveur.',
            _ => 'Inscription ou connexion refusée (HTTP ${response.statusCode}).',
          },
        };
        final header = response.headers['x-request-id'];
        final requestId = header != null && RegExp(r'^[a-fA-F0-9]{8,64}$').hasMatch(header) ? header : null;
        throw MemberAccountFailure(requestId == null ? message : '$message Référence : $requestId.',
          httpStatus: response.statusCode, serverCode: code, requestId: requestId);
      }
      late final Map<String, dynamic> envelope;
      try { envelope = jsonDecode(response.body) as Map<String, dynamic>; }
      catch (_) { throw const MemberAccountFailure('Réponse My DTM invalide. Le compte a peut-être été créé ; essayez « Se connecter ».'); }
      final data = envelope['data'] as Map<String, dynamic>?;
      final issued = data?['access_token'];
      final id = data?['member_id'];
      final tenant = data?['tenant_id'];
      final expires = DateTime.tryParse('${data?['expires_at'] ?? ''}');
      if (issued is! String || !RegExp(r'^[a-f0-9]{64}$').hasMatch(issued) || id == null || tenant is! int || tenant < 1 || expires == null) {
        throw const MemberAccountFailure('Session My DTM invalide. Le compte a peut-être été créé ; essayez « Se connecter ».');
      }
      _token = issued;_memberId = '$id';_tenantId = tenant;_expires = expires.toUtc();
      _email = email.trim(); _displayName = register ? displayName?.trim() : null; _photoUrl=null; _canPublishThoughts=false; _thoughtsRole=null;
      try {
        await _storage.write(key: 'smartdtm.member.token', value: issued);
        await _storage.write(key: 'smartdtm.member.id', value: _memberId);
        await _storage.write(key: 'smartdtm.member.expires', value: expires.toIso8601String());
        await _storage.write(key: 'smartdtm.member.tenant', value: '$tenant');
        await _storage.write(key: 'smartdtm.member.email', value: _email);
        await _storage.write(key: 'smartdtm.member.name', value: _displayName);
      } catch (_) {
        _token = null; _memberId = null; _tenantId = null; _expires = null;
        throw MemberAccountFailure(register
          ? 'Le serveur a créé le compte, mais l’appareil n’a pas enregistré la session. Ne recréez pas le compte ; essayez « Se connecter ».'
          : 'Connexion acceptée, mais l’appareil n’a pas enregistré la session locale.');
      }
      try { await refreshProfile(); }
      on MemberAccountFailure catch (failure) { if (failure.httpStatus == 401) rethrow; }
      catch (_) { /* Session remains usable while profile is unavailable. */ }
    } finally { _loading = false; notifyListeners(); }
  }

  Future<void> refreshProfile() async {
    final bearer = token;
    if (bearer == null) return;
    final response = await _client.get(Uri.parse('$_apiBaseUrl/member/me'),
      headers: {'Authorization': 'Bearer $bearer'}).timeout(const Duration(seconds: 20));
    if (response.statusCode == 401) {
      _token = null; _expires = null;
      await _storage.delete(key: 'smartdtm.member.token');
      await _storage.delete(key: 'smartdtm.member.expires');
      notifyListeners();
      throw const MemberAccountFailure('Session My DTM expirée ou révoquée. Connectez-vous à nouveau.', httpStatus: 401);
    }
    if (response.statusCode != 200) throw StateError('Profil indisponible.');
    final data = (jsonDecode(response.body) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
    _email = data['email'] as String?;
    _displayName = data['display_name'] as String?;
    final photo=data['photo_url'];
    _photoUrl=photo is String && RegExp(r'^/uploads/members/[1-9][0-9]*/[a-f0-9]{40}\.(png|jpg|webp)$').hasMatch(photo) ? Uri.parse(_apiBaseUrl).origin+photo : null;
    _canPublishThoughts=data['can_publish_thoughts']==true;
    _thoughtsRole=data['thoughts_role'] as String?;
    try {
      await _storage.write(key: 'smartdtm.member.email', value: _email);
      await _storage.write(key: 'smartdtm.member.name', value: _displayName);
      await _storage.write(key: 'smartdtm.member.photo', value: _photoUrl);
    } catch (_) { /* Profile is still available in memory. */ }
    notifyListeners();
  }

  Future<void> updateProfile(String name) async {
    await _postAuthenticated('profile', {'display_name': name.trim()});
    await refreshProfile();
  }
  Future<void> updatePhoto(XFile file) async {
    final bearer=token;
    if(bearer==null) throw const MemberAccountFailure('Connexion requise.');
    final bytes=await file.readAsBytes();
    if(bytes.isEmpty || bytes.length>5*1024*1024) throw const MemberAccountFailure('Photo invalide (5 Mo maximum).');
    final request=http.MultipartRequest('POST',Uri.parse('$_apiBaseUrl/member/profile/photo'))
      ..headers['Authorization']='Bearer $bearer'
      ..files.add(http.MultipartFile.fromBytes('image',bytes,filename:file.name));
    final response=await http.Response.fromStream(await _client.send(request).timeout(const Duration(seconds: 30)));
    if(response.statusCode!=201) throw MemberAccountFailure('Photo refusée (HTTP ${response.statusCode}).');
    await refreshProfile();
  }
  Future<void> removePhoto() async {
    final bearer=token;if(bearer==null) throw const MemberAccountFailure('Connexion requise.');
    final response=await _client.delete(Uri.parse('$_apiBaseUrl/member/profile/photo'),headers:{'Authorization':'Bearer $bearer'}).timeout(const Duration(seconds: 20));
    if(response.statusCode!=200) throw MemberAccountFailure('Suppression refusée (HTTP ${response.statusCode}).');
    await refreshProfile();
  }
  Future<void> changePassword(String oldPassword, String newPassword) async {
    await _postAuthenticated('password', {'old_password': oldPassword, 'new_password': newPassword});
  }
  Future<void> _postAuthenticated(String path, Map<String, dynamic> body) async {
    final bearer = token;
    if (bearer == null) throw StateError('Connexion requise.');
    final response = await _client.post(Uri.parse('$_apiBaseUrl/member/$path'),
      headers: {'Authorization': 'Bearer $bearer', 'Content-Type': 'application/json'},
      body: jsonEncode(body)).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw StateError('Opération refusée (HTTP ${response.statusCode}).');
  }

  Future<void> signOut() async {
    final bearer = token;
    _token = null;_memberId = null;_tenantId = null;_expires = null;_email = null;_displayName = null;_photoUrl=null;_canPublishThoughts=false;_thoughtsRole=null;notifyListeners();
    await _storage.delete(key: 'smartdtm.member.token');
    await _storage.delete(key: 'smartdtm.member.id');
    await _storage.delete(key: 'smartdtm.member.expires');
    await _storage.delete(key: 'smartdtm.member.tenant');
    await _storage.delete(key: 'smartdtm.member.email');
    await _storage.delete(key: 'smartdtm.member.name');
    await _storage.delete(key: 'smartdtm.member.photo');
    if (bearer != null) {
      try { await _client.post(Uri.parse('$_apiBaseUrl/member/logout'), headers: {'Authorization': 'Bearer $bearer'}).timeout(const Duration(seconds: 5)); } catch (_) {}
    }
  }

  @override
  void dispose() { _client.close(); super.dispose(); }
}
