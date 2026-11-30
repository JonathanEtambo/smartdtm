import 'dart:convert';
import 'package:chbp_connect/features/replays/data/member_account.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('missing API URL is reported before a registration request', () async {
    final account = MemberAccount(apiBaseUrl: '', client: MockClient((_) async => fail('No request expected')));
    await expectLater(account.signIn('user@example.test', 'a-long-secret-password',
      register: true, displayName: 'Test User'), throwsA(isA<MemberAccountFailure>()
        .having((error) => error.message, 'message', contains('URL API SmartDTM absente'))));
    account.dispose();
  });

  test('registration reports server failure without echoing credentials', () async {
    final account = MemberAccount(apiBaseUrl: 'https://smartdtm.test/api/v1',
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/member/register');
        expect(jsonDecode(request.body)['display_name'], 'Test User');
        return http.Response(jsonEncode({'success': false, 'error': {'code': 'INTERNAL_ERROR'}}), 500,
          headers: {'x-request-id': 'deadbeef12345678'});
      }));
    try {
      await account.signIn('user@example.test', 'a-long-secret-password',
        register: true, displayName: 'Test User');
      fail('Expected a server error');
    } on MemberAccountFailure catch (error) {
      expect(error.httpStatus, 500);
      expect(error.message, contains('migrations 019/020'));
      expect(error.requestId, 'deadbeef12345678');
      expect(error.message, isNot(contains('a-long-secret-password')));
    } finally { account.dispose(); }
  });

  test('registration identifies an undeployed endpoint', () async {
    final account = MemberAccount(apiBaseUrl: 'https://smartdtm.test/api/v1',
      client: MockClient((_) async => http.Response('<html>Not found</html>', 404)));
    await expectLater(account.signIn('user@example.test', 'a-long-secret-password',
      register: true, displayName: 'Test User'), throwsA(isA<MemberAccountFailure>()
        .having((error) => error.httpStatus, 'HTTP status', 404)));
    account.dispose();
  });

  test('registration identifies missing My DTM schema', () async {
    final account = MemberAccount(apiBaseUrl: 'https://smartdtm.test/api/v1',
      client: MockClient((_) async => http.Response(jsonEncode({
        'success': false, 'error': {'code': 'MEMBER_SCHEMA_NOT_READY'}}), 503)));
    await expectLater(account.signIn('user@example.test', 'a-long-secret-password',
      register: true, displayName: 'Test User'), throwsA(isA<MemberAccountFailure>()
        .having((error) => error.serverCode, 'server code', 'MEMBER_SCHEMA_NOT_READY')));
    account.dispose();
  });
}
