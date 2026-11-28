import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'offline_video_store.dart';

/// A grant must come from a real faithful-account API. It is kept in memory.
class AuthorizedVideoGrant {
  const AuthorizedVideoGrant({
    required this.uri,
    required this.bearerToken,
    required this.videoId,
    required this.title,
    required this.expectedBytes,
    required this.sha256,
    required this.mediaVersion,
  });
  final Uri uri;
  final String bearerToken, videoId, title, sha256, mediaVersion;
  final int expectedBytes;
}

class DownloadControl {
  bool _cancelled = false;
  bool _discardPartial = false;
  void cancel({bool discardPartial = false}) {
    _cancelled = true;
    _discardPartial = discardPartial;
  }
}

class DownloadCancelled implements Exception {
  const DownloadCancelled();
}

class PrivateVideoDownloader {
  PrivateVideoDownloader({
    required this.client,
    required this.store,
    required this.allowedApiOrigin,
  });
  final http.Client client;
  final OfflineVideoStore store;
  final Uri allowedApiOrigin;

  Future<void> download({
    required int tenantId,
    required String accountId,
    required AuthorizedVideoGrant grant,
    DownloadControl? control,
    void Function(int received, int total)? onProgress,
  }) async {
    if (accountId.trim().isEmpty ||
        grant.bearerToken.trim().isEmpty ||
        grant.uri.scheme != 'https' ||
        allowedApiOrigin.scheme != 'https' ||
        grant.uri.host != allowedApiOrigin.host ||
        grant.uri.port != allowedApiOrigin.port ||
        grant.expectedBytes < 1) {
      throw ArgumentError('A valid authorized HTTPS download grant is required');
    }
    final stage = await store.stagingFile(
      tenantId: tenantId,
      accountId: accountId,
      videoId: grant.videoId,
    );
    var offset = await stage.exists() ? await stage.length() : 0;
    if (offset > grant.expectedBytes) {
      await stage.delete();
      offset = 0;
    }
    if (offset < grant.expectedBytes) {
      final request = http.Request('GET', grant.uri)
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer ${grant.bearerToken}'
        ..headers['Accept'] = 'video/mp4';
      if (offset > 0) request.headers['Range'] = 'bytes=$offset-';
      final response = await client.send(request);
      if (response.statusCode != 200 && response.statusCode != 206) {
        throw HttpException('Download denied: HTTP ${response.statusCode}');
      }
      final type = response.headers['content-type']?.split(';').first.trim();
      if (type != 'video/mp4') {
        throw const FormatException('Unexpected download content type');
      }
      if (response.statusCode == 206) {
        final range = response.headers['content-range'];
        final expectedStart = offset;
        final match = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(range ?? '');
        if (match == null ||
            int.parse(match.group(1)!) != expectedStart ||
            int.parse(match.group(3)!) != grant.expectedBytes) {
          throw const FormatException('Invalid partial content range');
        }
      } else if (offset > 0) {
        // Server ignored Range: restart, never append a full response.
        await stage.writeAsBytes(const [], flush: true);
        offset = 0;
      }
      final sink = stage.openWrite(mode: offset > 0 ? FileMode.append : FileMode.write);
      try {
        var received = offset;
        await for (final chunk in response.stream) {
          if (control?._cancelled ?? false) throw const DownloadCancelled();
          received += chunk.length;
          if (received > grant.expectedBytes) {
            throw const FormatException('Download exceeded expected size');
          }
          sink.add(chunk);
          onProgress?.call(received, grant.expectedBytes);
        }
        if (control?._cancelled ?? false) throw const DownloadCancelled();
      } finally {
        await sink.flush();
        await sink.close();
        if ((control?._cancelled ?? false) &&
            (control?._discardPartial ?? false) &&
            await stage.exists()) {
          await stage.delete();
        }
      }
    }
    await store.commit(
      tenantId: tenantId,
      accountId: accountId,
      videoId: grant.videoId,
      title: grant.title,
      expectedBytes: grant.expectedBytes,
      expectedSha256: grant.sha256,
      mediaVersion: grant.mediaVersion,
    );
  }
}
