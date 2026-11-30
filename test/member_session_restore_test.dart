import 'dart:convert';
import 'dart:io';
import 'package:chbp_connect/features/replays/data/member_account.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const base = 'https://smartdtm.test/api/v1';
  final issued = 'a' * 64;

  test('session and profile survive a new account instance', () async {
    FlutterSecureStorage.setMockInitialValues({});
    http.Response profile() => http.Response(jsonEncode({'success': true, 'data':
      {'id': 7, 'tenant_id': 1, 'email': 'member@example.test', 'display_name': 'Membre Test'}}), 200);
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/register')) return http.Response(jsonEncode({'success': true, 'data': {
        'access_token': issued, 'member_id': 7, 'tenant_id': 1,
        'expires_at': DateTime.now().toUtc().add(const Duration(days: 7)).toIso8601String(),
      }}), 201);
      if (request.url.path.endsWith('/me')) {
        return profile();
      }
      throw StateError('Unexpected route');
    });
    final first = MemberAccount(apiBaseUrl: base, client: client);
    await first.signIn('member@example.test', 'a-long-secret-password',
      register: true, displayName: 'Membre Test');
    expect(first.signedIn, isTrue);
    first.dispose();
    final second = MemberAccount(apiBaseUrl: base, client: MockClient((_) async => profile()));
    await second.restore();
    expect(second.signedIn, isTrue);
    expect(second.displayName, 'Membre Test');
    expect(second.offlineMemberId, '7');
    second.dispose();
  });

  test('temporary network failure retains a valid local session', () async {
    FlutterSecureStorage.setMockInitialValues({
      'smartdtm.member.token': issued,
      'smartdtm.member.id': '7',
      'smartdtm.member.tenant': '1',
      'smartdtm.member.expires': DateTime.now().toUtc().add(const Duration(days: 2)).toIso8601String(),
      'smartdtm.member.email': 'member@example.test',
      'smartdtm.member.name': 'Membre Test',
    });
    final account = MemberAccount(apiBaseUrl: base,
      client: MockClient((_) async => throw const SocketException('offline')));
    await account.restore();
    expect(account.signedIn, isTrue);
    expect(account.displayName, 'Membre Test');
    account.dispose();
  });

  test('confirmed 401 clears the session but keeps the offline profile id', () async {
    FlutterSecureStorage.setMockInitialValues({
      'smartdtm.member.token': issued,
      'smartdtm.member.id': '7',
      'smartdtm.member.tenant': '1',
      'smartdtm.member.expires': DateTime.now().toUtc().add(const Duration(days: 2)).toIso8601String(),
    });
    final account = MemberAccount(apiBaseUrl: base,
      client: MockClient((_) async => http.Response(jsonEncode({'success': false}), 401)));
    await account.restore();
    expect(account.signedIn, isFalse);
    expect(account.offlineMemberId, '7');
    expect(await const FlutterSecureStorage().read(key: 'smartdtm.member.token'), isNull);
    account.dispose();
  });
}
