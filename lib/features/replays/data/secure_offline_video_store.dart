import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as digest;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Encrypted per-record media. Neither staging nor committed files contain MP4 plaintext.
class SecureOfflineVideoStore {
  SecureOfflineVideoStore(this.root, this.keyBytes, {http.Client? client})
      : _client = client ?? http.Client();
  final Directory root;
  final List<int> keyBytes;
  final http.Client _client;
  final _cipher = AesGcm.with256bits();
  static const _recordBytes = 1024 * 1024;
  static Future<List<int>>? _deviceKeyFuture;

  static Future<SecureOfflineVideoStore> forCurrentDevice() async {
    final key = await (_deviceKeyFuture ??= _loadDeviceKey());
    final support = await getApplicationSupportDirectory();
    return SecureOfflineVideoStore(Directory('${support.path}${Platform.pathSeparator}smartdtm${Platform.pathSeparator}offline-v2'), key);
  }

  static Future<List<int>> _loadDeviceKey() async {
    const secure = FlutterSecureStorage();
    var encoded = await secure.read(key: 'smartdtm.offline.v2.key');
    if (encoded == null) {
      final random = Random.secure();
      encoded = base64Encode(List<int>.generate(32, (_) => random.nextInt(256)));
      await secure.write(key: 'smartdtm.offline.v2.key', value: encoded);
    }
    final key = base64Decode(encoded);
    if (key.length != 32) throw const FormatException('Offline key invalid');
    return key;
  }

  Directory _account(int tenant, String member) {
    if (tenant < 1 || member.isEmpty) throw ArgumentError('Member account required');
    final id = digest.sha256.convert(utf8.encode('$tenant:$member'));
    return Directory('${root.path}${Platform.pathSeparator}$id');
  }
  String _id(String videoId) => digest.sha256.convert(utf8.encode(videoId)).toString();
  File _file(int tenant, String member, String videoId, String extension) =>
      File('${_account(tenant, member).path}${Platform.pathSeparator}${_id(videoId)}$extension');
  List<int> _aad(int tenant, String member, String videoId, int index) =>
      utf8.encode('SmartDTM/v2/$tenant/$member/$videoId/$index');
  SecretKey get _key => SecretKey(keyBytes);

  Future<void> download({required int tenant, required String member, required String videoId,
    required String title, required Uri url, required String token, required int expectedBytes,
    required String expectedSha256, required String mediaVersion, String thumbnailUrl = '',
    void Function(int, int)? onProgress, bool Function()? cancelled}) async {
    if (url.scheme != 'https' || token.isEmpty || expectedBytes <= 0 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(expectedSha256) || mediaVersion.isEmpty) {
      throw ArgumentError('Verified HTTPS download grant required');
    }
    final dir = _account(tenant, member);
    await dir.create(recursive: true);
    final stage = _file(tenant, member, videoId, '.sdtm.part');
    final media = _file(tenant, member, videoId, '.sdtm');
    final meta = _file(tenant, member, videoId, '.json');
    final resume = _file(tenant, member, videoId, '.resume.json');
    if (await media.exists()) throw const FileSystemException('Already downloaded');
    var offset = 0;
    var record = 0;
    if (await stage.exists() && await resume.exists()) {
      try {
        final previous = jsonDecode(await resume.readAsString());
        if (previous is! Map<String, dynamic> || previous['bytes'] != expectedBytes ||
            previous['sha256'] != expectedSha256 || previous['version'] != mediaVersion) {
          throw const FormatException('Resume metadata mismatch');
        }
        await for (final block in _plain(stage, tenant, member, videoId)) {
          offset += block.length;
          record++;
        }
        if (offset >= expectedBytes) throw const FormatException('Resume already complete');
      } catch (_) {
        await stage.delete(); await resume.delete(); offset = 0; record = 0;
      }
    } else {
      if (await stage.exists()) await stage.delete();
      if (await resume.exists()) await resume.delete();
    }
    await resume.writeAsString(jsonEncode({'bytes': expectedBytes,
      'sha256': expectedSha256, 'version': mediaVersion}), flush: true);
    final request = http.Request('GET', url)
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'video/mp4';
    if (offset > 0) request.headers['Range'] = 'bytes=$offset-';
    final response = await _client.send(request);
    if ((response.statusCode != 200 && response.statusCode != 206) ||
        response.headers['content-type']?.split(';').first.trim() != 'video/mp4') {
      throw HttpException('Download refused: HTTP ${response.statusCode}');
    }
    if (response.statusCode == 206) {
      final match = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(response.headers['content-range'] ?? '');
      if (match == null || int.parse(match.group(1)!) != offset ||
          int.parse(match.group(3)!) != expectedBytes) {
        throw const FormatException('Invalid download range');
      }
    } else if (offset > 0) {
      await stage.delete(); offset = 0; record = 0;
    }
    final sink = stage.openWrite(mode: offset > 0 ? FileMode.append : FileMode.write);
    final pending = BytesBuilder(copy: false);
    var count = offset;
    try {
      Future<void> seal(List<int> plain) async {
        final box = await _cipher.encrypt(plain, secretKey: _key,
          aad: _aad(tenant, member, videoId, record++));
        final length = ByteData(4)..setUint32(0, plain.length, Endian.big);
        sink.add(length.buffer.asUint8List());
        sink.add(box.nonce); sink.add(box.mac.bytes); sink.add(box.cipherText);
      }
      await for (final chunk in response.stream) {
        if (cancelled?.call() == true) throw const DownloadInterrupted();
        count += chunk.length;
        if (count > expectedBytes) throw const FormatException('Download exceeds expected size');
        pending.add(chunk);
        while (pending.length >= _recordBytes) {
          final all = pending.takeBytes();
          await seal(all.sublist(0, _recordBytes));
          if (all.length > _recordBytes) pending.add(all.sublist(_recordBytes));
        }
        onProgress?.call(count, expectedBytes);
      }
      if (cancelled?.call() == true) throw const DownloadInterrupted();
      if (pending.length > 0) await seal(pending.takeBytes());
      await sink.flush(); await sink.close();
      if (count != expectedBytes) throw const FormatException('Incomplete download');
      final actual = await digest.sha256.bind(_plain(stage, tenant, member, videoId)).first;
      if (actual.toString() != expectedSha256) throw const FormatException('Download digest mismatch');
      await stage.rename(media.path);
      if (await resume.exists()) await resume.delete();
      final temporary = File('${meta.path}.part');
      try {
        final thumbUri = Uri.tryParse(thumbnailUrl);
        if (thumbUri != null && thumbUri.scheme == 'https' && thumbUri.host == url.host && thumbUri.port == url.port) {
          try {
            final thumbRequest = http.Request('GET', thumbUri)..followRedirects = false;
            final response = await _client.send(thumbRequest).timeout(const Duration(seconds: 10));
            if (response.statusCode == 200 && (response.headers['content-type'] ?? '').startsWith('image/')) {
              final imageBytes = BytesBuilder(copy: false);
              await for (final chunk in response.stream) {
                if (imageBytes.length + chunk.length > 2 * 1024 * 1024) throw const FormatException('Thumbnail too large');
                imageBytes.add(chunk);
              }
              await _file(tenant, member, videoId, '.thumb').writeAsBytes(imageBytes.takeBytes(), flush: true);
            }
          } catch (_) { /* Thumbnail is optional; media integrity remains mandatory. */ }
        }
        await temporary.writeAsString(jsonEncode({'tenant': tenant,'member': member,'id': videoId,
          'title': title,'bytes': count,'sha256': expectedSha256,'version': mediaVersion,
          'thumbnail': thumbnailUrl,'downloaded_at': DateTime.now().toUtc().toIso8601String()}), flush: true);
        await temporary.rename(meta.path);
      } catch (_) {
        if (await media.exists()) await media.delete();
        final thumb = _file(tenant, member, videoId, '.thumb');
        if (await thumb.exists()) await thumb.delete();
        rethrow;
      }
    } catch (error) {
      try { await sink.close(); } catch (_) {}
      if (error is! DownloadInterrupted) {
        if (await stage.exists()) await stage.delete();
        if (await resume.exists()) await resume.delete();
      }
      rethrow;
    }
  }

  Future<List<int>> _read(RandomAccessFile file, int count) async {
    final result = <int>[];
    while (result.length < count) {
      final part = await file.read(count - result.length);
      if (part.isEmpty) throw const FormatException('Encrypted record truncated');
      result.addAll(part);
    }
    return result;
  }

  Stream<List<int>> _plain(File media, int tenant, String member, String videoId) async* {
    final file = await media.open();
    var index = 0;
    try {
      while (await file.position() < await file.length()) {
        final lengthBytes = await _read(file, 4);
        final length = ByteData.sublistView(Uint8List.fromList(lengthBytes)).getUint32(0, Endian.big);
        if (length == 0 || length > _recordBytes) throw const FormatException('Encrypted record length invalid');
        final nonce = await _read(file, 12);
        final mac = await _read(file, 16);
        final ciphertext = await _read(file, length);
        final plain = await _cipher.decrypt(SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
          secretKey: _key, aad: _aad(tenant, member, videoId, index++));
        yield plain;
      }
    } finally { await file.close(); }
  }

  Stream<List<int>> _range(File media, int tenant, String member, String videoId,
      int start, int end) async* {
    final file = await media.open();
    var index = 0, cursor = 0;
    try {
      while (await file.position() < await file.length() && cursor <= end) {
        final lengthBytes = await _read(file, 4);
        final length = ByteData.sublistView(Uint8List.fromList(lengthBytes)).getUint32(0, Endian.big);
        if (length == 0 || length > _recordBytes) throw const FormatException('Encrypted record length invalid');
        final nonce = await _read(file, 12);
        final mac = await _read(file, 16);
        if (cursor + length <= start) {
          await file.setPosition(await file.position() + length);
        } else {
          final ciphertext = await _read(file, length);
          final plain = await _cipher.decrypt(SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
            secretKey: _key, aad: _aad(tenant, member, videoId, index));
          final from = max(0, start - cursor);
          final to = min(length, end - cursor + 1);
          if (from < to) yield plain.sublist(from, to);
        }
        cursor += length;
        index++;
      }
    } finally { await file.close(); }
  }

  Future<OfflinePlayback?> openPlayback({required int tenant, required String member, required String videoId}) async {
    final media = _file(tenant, member, videoId, '.sdtm');
    final meta = _file(tenant, member, videoId, '.json');
    if (!await media.exists() || !await meta.exists()) return null;
    final value = jsonDecode(await meta.readAsString());
    if (value is! Map<String, dynamic> || value['tenant'] != tenant || value['member'] != member ||
        value['id'] != videoId || value['bytes'] is! int || value['sha256'] is! String) { return null; }
    final size = value['bytes'] as int;
    final hash = await digest.sha256.bind(_plain(media, tenant, member, videoId)).first;
    if (hash.toString() != value['sha256']) return null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final path = '/${base64UrlEncode(List<int>.generate(24, (_) => Random.secure().nextInt(256)))}.mp4';
    unawaited(() async {
      await for (final request in server) {
        if (request.uri.path != path || !request.connectionInfo!.remoteAddress.isLoopback ||
            (request.method != 'GET' && request.method != 'HEAD')) {
          request.response.statusCode = HttpStatus.forbidden; await request.response.close(); continue;
        }
        var start = 0, end = size - 1;
        final range = request.headers.value(HttpHeaders.rangeHeader);
        if (range != null) {
          final match = RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(range);
          if (match == null || (match.group(1)!.isEmpty && match.group(2)!.isEmpty)) {
            request.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
            request.response.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$size');
            await request.response.close(); continue;
          }
          if (match.group(1)!.isEmpty) {
            final suffix = int.parse(match.group(2)!);
            if (suffix < 1) {
              request.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
              request.response.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$size');
              await request.response.close(); continue;
            }
            start = max(0, size - suffix);
          } else {
            start = int.parse(match.group(1)!);
            if (match.group(2)!.isNotEmpty) end = int.parse(match.group(2)!);
          }
          if (start >= size || end < start) {
            request.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
            request.response.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$size');
            await request.response.close(); continue;
          }
          end = min(end, size - 1);
          request.response.statusCode = HttpStatus.partialContent;
          request.response.headers.set(HttpHeaders.contentRangeHeader, 'bytes $start-$end/$size');
        }
        request.response.headers.contentType = ContentType('video', 'mp4');
        request.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
        request.response.contentLength = end - start + 1;
        if (request.method == 'GET') {
          try {
            await for (final block in _range(media, tenant, member, videoId, start, end)) {
              request.response.add(block);
            }
          } catch (_) { request.response.detachSocket().then((s) => s.destroy()); continue; }
        }
        await request.response.close();
      }
    }());
    return OfflinePlayback(Uri.parse('http://127.0.0.1:${server.port}$path').toString(), () => server.close(force: true));
  }

  Future<void> remove({required int tenant, required String member, required String videoId}) async {
    for (final ext in ['.sdtm', '.sdtm.part', '.json', '.json.part', '.thumb', '.resume.json']) {
      final file = _file(tenant, member, videoId, ext);
      if (await file.exists()) await file.delete();
    }
  }
  Future<List<SecureOfflineVideo>> list({required int tenant, required String member}) async {
    final directory = _account(tenant, member);
    if (!await directory.exists()) return [];
    final items = <SecureOfflineVideo>[];
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      try {
        final value = jsonDecode(await entry.readAsString());
        if (value is! Map<String, dynamic> || value['tenant'] != tenant ||
            value['member'] != member || value['id'] is! String ||
            value['bytes'] is! int || value['title'] is! String) { continue; }
        final id = value['id'] as String;
        if (!await _file(tenant, member, id, '.sdtm').exists()) continue;
        final thumbnail = _file(tenant, member, id, '.thumb');
        items.add(SecureOfflineVideo(id, value['title'] as String,
          value['bytes'] as int, DateTime.tryParse('${value['downloaded_at'] ?? ''}'),
          await thumbnail.exists() ? thumbnail : null));
      } catch (_) { /* An incomplete manifest is not a completed download. */ }
    }
    items.sort((a, b) => (b.downloadedAt ?? DateTime(1970)).compareTo(a.downloadedAt ?? DateTime(1970)));
    return items;
  }
  void close() => _client.close();
}

class SecureOfflineVideo {
  const SecureOfflineVideo(this.id, this.title, this.bytes, this.downloadedAt, this.thumbnailFile);
  final String id, title;
  final File? thumbnailFile;
  final int bytes;
  final DateTime? downloadedAt;
}

class OfflinePlayback {
  const OfflinePlayback(this.url, this.close);
  final String url;
  final Future<void> Function() close;
}
class DownloadInterrupted implements Exception { const DownloadInterrupted(); }
