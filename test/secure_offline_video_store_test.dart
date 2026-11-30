import 'dart:convert';
import 'dart:io';
import 'package:chbp_connect/features/replays/data/secure_offline_video_store.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('real MP4 playback serves head, suffix and full ranges', () async {
    final root = await Directory.systemTemp.createTemp('smartdtm-real-mp4-');
    final bytes = await File('assets/videos/chbp_intro.mp4').readAsBytes();
    expect(utf8.decode(bytes.sublist(4, 8)), 'ftyp');
    final store = SecureOfflineVideoStore(root, List<int>.filled(32, 6),
      client: MockClient((_) async => http.Response.bytes(bytes, 200,
        headers: {'content-type': 'video/mp4'})));
    try {
      await store.download(tenant: 1, member: 'guest', videoId: '10', title: 'Video',
        url: Uri.parse('https://vod.example.test/api/v1/media/replays/10/download'),
        token: 'token', expectedBytes: bytes.length,
        expectedSha256: sha256.convert(bytes).toString(), mediaVersion: 'v1');
      final playback = await store.openPlayback(tenant: 1, member: 'guest', videoId: '10');
      expect(playback, isNotNull);
      expect(Uri.parse(playback!.url).path, endsWith('.mp4'));
      final client = HttpClient();
      try {
        Future<(int, List<int>, HttpClientResponse)> fetch(String? range, String method) async {
          final request = await client.openUrl(method, Uri.parse(playback.url));
          if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);
          final response = await request.close();
          final body = await response.fold<List<int>>(<int>[], (all, chunk) => all..addAll(chunk));
          return (response.statusCode, body, response);
        }
        final head = await fetch(null, 'HEAD');
        expect(head.$1, 200); expect(head.$2, isEmpty);
        expect(head.$3.headers.contentType?.mimeType, 'video/mp4');
        final first = await fetch('bytes=0-31', 'GET');
        expect(first.$1, 206); expect(first.$2, bytes.sublist(0, 32));
        final tail = await fetch('bytes=-128', 'GET');
        expect(tail.$1, 206); expect(tail.$2, bytes.sublist(bytes.length - 128));
        final full = await fetch(null, 'GET');
        expect(full.$1, 200); expect(full.$2, bytes);
      } finally { client.close(force: true); await playback.close(); }
    } finally { store.close(); await root.delete(recursive: true); }
  });

  test('download commits only authenticated ciphertext and rejects tampering', () async {
    final root = await Directory.systemTemp.createTemp('smartdtm-secure-video-');
    final bytes = utf8.encode('original test media payload');
    final client = MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer test-token');
      return http.Response.bytes(bytes, 200, headers: {'content-type': 'video/mp4'});
    });
    final store = SecureOfflineVideoStore(root, List<int>.filled(32, 7), client: client);
    try {
      await store.download(tenant: 3, member: 'member-9', videoId: '41',
        title: 'Test', url: Uri.parse('https://vod.example.test/api/v1/media/replays/41/download'),
        token: 'test-token', expectedBytes: bytes.length,
        expectedSha256: sha256.convert(bytes).toString(), mediaVersion: 'v1');
      final directory = root.listSync(recursive: true).whereType<File>().toList();
      expect(directory.any((file) => file.path.endsWith('.mp4') || file.path.endsWith('.part')), isFalse);
      final encrypted = directory.singleWhere((file) => file.path.endsWith('.sdtm'));
      final ciphertext = await encrypted.readAsBytes();
      expect(ciphertext, isNot(equals(bytes)));
      expect(_containsSequence(ciphertext, bytes), isFalse);
      final playback = await store.openPlayback(tenant: 3, member: 'member-9', videoId: '41');
      expect(playback, isNotNull);
      final httpClient = HttpClient();
      try {
        final request = await httpClient.getUrl(Uri.parse(playback!.url));
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=3-8');
        final response = await request.close();
        expect(response.statusCode, 206);
        final received = await response.fold<List<int>>(<int>[], (all, chunk) => all..addAll(chunk));
        expect(received, bytes.sublist(3, 9));
      } finally { httpClient.close(force: true); }
      await playback.close();
      final file = await encrypted.open(mode: FileMode.append);
      await file.writeByte(1); await file.close();
      await expectLater(store.openPlayback(tenant: 3, member: 'member-9', videoId: '41'), throwsFormatException);
    } finally {
      store.close();
      await root.delete(recursive: true);
    }
  });

  test('cancelled encrypted transfer resumes with a validated HTTP range', () async {
    final root = await Directory.systemTemp.createTemp('smartdtm-secure-resume-');
    final bytes = List<int>.generate(1024 * 1024 + 3, (i) => i % 251);
    final ranges = <String?>[];
    final client = MockClient((request) async {
      ranges.add(request.headers['range']);
      if (ranges.length == 1) {
        return http.Response.bytes(bytes, 200, headers: {'content-type': 'video/mp4'});
      }
      return http.Response.bytes(bytes.sublist(1024 * 1024), 206,
        headers: {'content-type': 'video/mp4',
          'content-range': 'bytes ${1024 * 1024}-${bytes.length - 1}/${bytes.length}'});
    });
    final store = SecureOfflineVideoStore(root, List<int>.filled(32, 4), client: client);
    var cancel = false;
    try {
      Future<void> args(bool Function()? cancelled) => store.download(tenant: 1,
        member: 'member', videoId: '5', title: 'Resume',
        url: Uri.parse('https://vod.example.test/api/v1/media/replays/5/download'),
        token: 'token', expectedBytes: bytes.length,
        expectedSha256: sha256.convert(bytes).toString(), mediaVersion: 'v1',
        cancelled: cancelled, onProgress: (_, _) => cancel = true);
      await expectLater(args(() => cancel), throwsA(isA<DownloadInterrupted>()));
      await args(null);
      expect(ranges, [null, 'bytes=${1024 * 1024}-']);
      final encrypted = root.listSync(recursive: true).whereType<File>()
        .singleWhere((file) => file.path.endsWith('.sdtm'));
      expect(await encrypted.length(), greaterThan(bytes.length));
      final playback = await store.openPlayback(tenant: 1, member: 'member', videoId: '5');
      expect(playback, isNotNull);
      final ready = playback!;
      final httpClient = HttpClient();
      try {
        final request = await httpClient.getUrl(Uri.parse(ready.url));
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=${1024 * 1024}-');
        final response = await request.close();
        expect(response.statusCode, 206);
        final received = await response.fold<List<int>>(<int>[], (all, chunk) => all..addAll(chunk));
        expect(received, bytes.sublist(1024 * 1024));
      } finally {
        httpClient.close(force: true);
        await ready.close();
      }
    } finally {
      store.close(); await root.delete(recursive: true);
    }
  });
}

bool _containsSequence(List<int> haystack, List<int> needle) {
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    var match = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) { match = false; break; }
    }
    if (match) return true;
  }
  return false;
}
