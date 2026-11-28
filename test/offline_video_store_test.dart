import 'dart:convert';
import 'dart:io';
import 'package:chbp_connect/features/replays/data/offline_video_store.dart';
import 'package:chbp_connect/features/replays/data/replay_dto.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('private store verifies integrity and isolates faithful accounts', () async {
    final root = await Directory.systemTemp.createTemp('smartdtm-offline-test-');
    try {
      final store = OfflineVideoStore(root);
      final bytes = utf8.encode('local test bytes');
      final stage = await store.stagingFile(
        tenantId: 1,
        accountId: 'alice',
        videoId: '42',
      );
      await stage.writeAsBytes(bytes);
      await store.commit(
        tenantId: 1,
        accountId: 'alice',
        videoId: '42',
        title: 'Original',
        expectedBytes: bytes.length,
        expectedSha256: sha256.convert(bytes).toString(),
        mediaVersion: 'v1',
      );
      expect((await store.list(tenantId: 1, accountId: 'alice')).single.id, '42');
      expect(await store.list(tenantId: 1, accountId: 'bob'), isEmpty);
      final path = await store.verifiedPlaybackPath(
        tenantId: 1,
        accountId: 'alice',
        videoId: '42',
      );
      expect(path, isNotNull);
      expect(path, isNot(contains('Downloads')));
      await File(path!).writeAsString('tampered');
      expect(await store.verifiedPlaybackPath(
        tenantId: 1,
        accountId: 'alice',
        videoId: '42',
      ), isNull);
      await store.remove(tenantId: 1, accountId: 'alice', videoId: '42');
      expect(await store.list(tenantId: 1, accountId: 'alice'), isEmpty);
    } finally {
      await _removeTestDirectory(root);
    }
  });

  test('incomplete staging never appears as a download', () async {
    final root = await Directory.systemTemp.createTemp('smartdtm-offline-test-');
    try {
      final store = OfflineVideoStore(root);
      final stage = await store.stagingFile(
        tenantId: 1,
        accountId: 'alice',
        videoId: '43',
      );
      await stage.writeAsString('short');
      await expectLater(
        store.commit(
          tenantId: 1,
          accountId: 'alice',
          videoId: '43',
          title: 'Incomplete',
          expectedBytes: 100,
          expectedSha256: '0' * 64,
          mediaVersion: 'v1',
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await store.list(tenantId: 1, accountId: 'alice'), isEmpty);
    } finally {
      await _removeTestDirectory(root);
    }
  });

  test('download action needs a verified original and integrity metadata', () {
    final base = <String, dynamic>{
      'id': 1,
      'video_type': 'mp4',
      'video_url': 'https://live.fermekilo6.com/uploads/replays/1/real.mp4',
      'download_allowed': 1,
    };
    expect(ReplayDto(base).toDomain().downloadAllowed, isFalse);
    expect(ReplayDto({
      ...base,
      'output_file_bytes': '16',
      'output_sha256': 'a' * 64,
      'media_version': 'v1',
    }).toDomain().downloadAllowed, isTrue);
  });
}

Future<void> _removeTestDirectory(Directory directory) async {
  final allowed = '${Directory.systemTemp.absolute.path}${Platform.pathSeparator}'
      'smartdtm-offline-test-';
  if (!directory.absolute.path.startsWith(allowed)) {
    throw StateError('Unexpected test cleanup path');
  }
  await directory.delete(recursive: true);
}
