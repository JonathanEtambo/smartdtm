import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

/// Local verified media only. Network authorization belongs to a separate
/// faithful-account API and is deliberately not inferred from admin sessions.
class OfflineVideoStore {
  OfflineVideoStore(this.root);

  final Directory root;

  static Future<OfflineVideoStore> forCurrentDevice() async {
    final support = await getApplicationSupportDirectory();
    return OfflineVideoStore(
      Directory('${support.path}${Platform.pathSeparator}smartdtm'
          '${Platform.pathSeparator}offline-v1'),
    );
  }

  Directory accountDirectory({required int tenantId, required String accountId}) {
    if (tenantId < 1 || accountId.trim().isEmpty) {
      throw ArgumentError('A valid faithful account is required');
    }
    final key = sha256.convert(utf8.encode('$tenantId:${accountId.trim()}'));
    return Directory('${root.path}${Platform.pathSeparator}$key');
  }

  String _fileId(String videoId) {
    if (videoId.trim().isEmpty) throw ArgumentError('Video ID required');
    return sha256.convert(utf8.encode(videoId)).toString();
  }

  Future<File> stagingFile({
    required int tenantId,
    required String accountId,
    required String videoId,
  }) async {
    final directory = accountDirectory(tenantId: tenantId, accountId: accountId);
    await directory.create(recursive: true);
    return File('${directory.path}${Platform.pathSeparator}${_fileId(videoId)}.part');
  }

  /// Commits only a complete file whose size and digest match the API metadata.
  Future<void> commit({
    required int tenantId,
    required String accountId,
    required String videoId,
    required String title,
    required int expectedBytes,
    required String expectedSha256,
    required String mediaVersion,
  }) async {
    if (expectedBytes < 1 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(expectedSha256) ||
        mediaVersion.isEmpty) {
      throw ArgumentError('Verified size, SHA-256 and version are required');
    }
    final stage = await stagingFile(
      tenantId: tenantId,
      accountId: accountId,
      videoId: videoId,
    );
    if (!await stage.exists() || await stage.length() != expectedBytes) {
      throw const FileSystemException('Incomplete offline video');
    }
    final digest = await _sha256(stage);
    if (digest != expectedSha256) {
      throw const FileSystemException('Corrupted offline video');
    }
    final directory = accountDirectory(tenantId: tenantId, accountId: accountId);
    final basename = _fileId(videoId);
    final media = File('${directory.path}${Platform.pathSeparator}$basename.mp4');
    final metadata = File('${directory.path}${Platform.pathSeparator}$basename.json');
    final metadataTemp = File('${metadata.path}.part');
    if (await media.exists() || await metadata.exists()) {
      throw const FileSystemException('Video already downloaded');
    }
    await stage.rename(media.path);
    try {
      await metadataTemp.writeAsString(jsonEncode({
        'video_id': videoId,
        'title': title,
        'file_bytes': expectedBytes,
        'sha256': expectedSha256,
        'media_version': mediaVersion,
        'downloaded_at': DateTime.now().toUtc().toIso8601String(),
      }), flush: true);
      if (await metadata.exists()) await metadata.delete();
      await metadataTemp.rename(metadata.path);
    } catch (_) {
      if (await media.exists()) await media.delete();
      if (await metadataTemp.exists()) await metadataTemp.delete();
      rethrow;
    }
  }

  Future<List<OfflineVideo>> list({
    required int tenantId,
    required String accountId,
  }) async {
    final directory = accountDirectory(tenantId: tenantId, accountId: accountId);
    if (!await directory.exists()) return [];
    final result = <OfflineVideo>[];
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      try {
        final json = jsonDecode(await entry.readAsString());
        if (json is! Map<String, dynamic>) continue;
        final id = json['video_id'];
        if (id is! String || _fileId(id) != _basename(entry.path, '.json')) continue;
        final media = File('${directory.path}${Platform.pathSeparator}${_fileId(id)}.mp4');
        if (!await media.exists() || await media.length() != json['file_bytes']) continue;
        result.add(OfflineVideo(
          id: id,
          title: '${json['title'] ?? ''}',
          bytes: json['file_bytes'] as int,
          sha256: '${json['sha256'] ?? ''}',
          mediaVersion: '${json['media_version'] ?? ''}',
          downloadedAt: DateTime.tryParse('${json['downloaded_at'] ?? ''}'),
        ));
      } catch (_) {
        // An interrupted metadata write never becomes a completed download.
      }
    }
    result.sort((a, b) => (b.downloadedAt ?? DateTime(1970))
        .compareTo(a.downloadedAt ?? DateTime(1970)));
    return result;
  }

  Future<String?> verifiedPlaybackPath({
    required int tenantId,
    required String accountId,
    required String videoId,
  }) async {
    final directory = accountDirectory(tenantId: tenantId, accountId: accountId);
    final basename = _fileId(videoId);
    final metadata = File('${directory.path}${Platform.pathSeparator}$basename.json');
    final media = File('${directory.path}${Platform.pathSeparator}$basename.mp4');
    if (!await metadata.exists() || !await media.exists()) return null;
    try {
      final value = jsonDecode(await metadata.readAsString());
      if (value is! Map<String, dynamic> ||
          value['video_id'] != videoId ||
          value['file_bytes'] != await media.length() ||
          value['sha256'] != await _sha256(media)) {
        return null;
      }
      return media.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> remove({
    required int tenantId,
    required String accountId,
    required String videoId,
  }) async {
    final directory = accountDirectory(tenantId: tenantId, accountId: accountId);
    final basename = _fileId(videoId);
    for (final extension in ['.mp4', '.json', '.part', '.json.part']) {
      final file = File('${directory.path}${Platform.pathSeparator}$basename$extension');
      if (await file.exists()) await file.delete();
    }
  }

  static String _basename(String path, String extension) =>
      path.split(Platform.pathSeparator).last.replaceFirst(
        RegExp(RegExp.escape(extension) + r'$'),
        '',
      );

  static Future<String> _sha256(File file) async =>
      (await sha256.bind(file.openRead()).first).toString();
}

class OfflineVideo {
  const OfflineVideo({
    required this.id,
    required this.title,
    required this.bytes,
    required this.sha256,
    required this.mediaVersion,
    required this.downloadedAt,
  });
  final String id, title, sha256, mediaVersion;
  final int bytes;
  final DateTime? downloadedAt;
}
