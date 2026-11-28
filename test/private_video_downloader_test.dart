import 'dart:io';
import 'package:chbp_connect/features/replays/data/offline_video_store.dart';
import 'package:chbp_connect/features/replays/data/private_video_downloader.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('authorized download resumes with Range and commits verified bytes', () async {
    final root = await Directory.systemTemp.createTemp('smartdtm-download-test-');
    final bytes = [1, 2, 3, 4, 5, 6];
    final requests = <String?>[];
    final client = MockClient((request) async {
      requests.add(request.headers['range']);
      expect(request.headers['authorization'], 'Bearer faithful-token');
      return http.Response.bytes(
        bytes.skip(3).toList(),
        206,
        headers: {
          'content-type': 'video/mp4',
          'content-range': 'bytes 3-5/6',
        },
      );
    });
    try {
      final store = OfflineVideoStore(root);
      final stage = await store.stagingFile(
        tenantId: 1,
        accountId: 'faithful-1',
        videoId: '7',
      );
      await stage.writeAsBytes(bytes.take(3).toList());
      final progress = <int>[];
      await PrivateVideoDownloader(
        client: client,
        store: store,
        allowedApiOrigin: Uri.parse('https://vod.example.test'),
      ).download(
        tenantId: 1,
        accountId: 'faithful-1',
        grant: AuthorizedVideoGrant(
          uri: Uri.parse('https://vod.example.test/api/v1/replays/7/download'),
          bearerToken: 'faithful-token',
          videoId: '7',
          title: 'Original',
          expectedBytes: bytes.length,
          sha256: sha256.convert(bytes).toString(),
          mediaVersion: 'v1',
        ),
        onProgress: (received, _) => progress.add(received),
      );
      expect(requests, ['bytes=3-']);
      expect(progress, [6]);
      final path = await store.verifiedPlaybackPath(
        tenantId: 1,
        accountId: 'faithful-1',
        videoId: '7',
      );
      expect(await File(path!).readAsBytes(), bytes);
    } finally {
      client.close();
      await _removeTestDirectory(root);
    }
  });

  test('missing faithful token never requests a download', () async {
    final root = await Directory.systemTemp.createTemp('smartdtm-download-test-');
    var requested = false;
    final client = MockClient((_) async {
      requested = true;
      return http.Response('', 200);
    });
    try {
      final store = OfflineVideoStore(root);
      await expectLater(
        PrivateVideoDownloader(
          client: client,
          store: store,
          allowedApiOrigin: Uri.parse('https://vod.example.test'),
        ).download(
          tenantId: 1,
          accountId: 'faithful-1',
          grant: AuthorizedVideoGrant(
            uri: Uri.parse('https://vod.example.test/api/v1/replays/7/download'),
            bearerToken: '',
            videoId: '7',
            title: 'Original',
            expectedBytes: 1,
            sha256: '0' * 64,
            mediaVersion: 'v1',
          ),
        ),
        throwsArgumentError,
      );
      expect(requested, isFalse);
    } finally {
      client.close();
      await _removeTestDirectory(root);
    }
  });
}

Future<void> _removeTestDirectory(Directory directory) async {
  final allowed = '${Directory.systemTemp.absolute.path}${Platform.pathSeparator}'
      'smartdtm-download-test-';
  if (!directory.absolute.path.startsWith(allowed)) {
    throw StateError('Unexpected test cleanup path');
  }
  await directory.delete(recursive: true);
}
