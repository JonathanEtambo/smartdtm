import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

class AiModelFile {
  const AiModelFile({
    required this.name,
    required this.url,
    required this.bytes,
    required this.sha256,
  });
  final String name, url, sha256;
  final int bytes;
}

class AiModelDescriptor {
  const AiModelDescriptor({
    required this.id,
    required this.version,
    required this.files,
  });
  final String id, version;
  final List<AiModelFile> files;
  int get bytes => files.fold(0, (total, file) => total + file.bytes);
}

const omnilingualAsrModel = AiModelDescriptor(
  id: 'sherpa-onnx-omnilingual-asr-1600-languages-300M-ctc-int8',
  version: '2025-11-12@6abf1ece20cd2308bdb7d13cd78ec1c44fa4c094',
  files: [
    AiModelFile(
      name: 'model.int8.onnx',
      url:
          'https://huggingface.co/csukuangfj/sherpa-onnx-omnilingual-asr-1600-languages-300M-ctc-int8-2025-11-12/resolve/6abf1ece20cd2308bdb7d13cd78ec1c44fa4c094/model.int8.onnx',
      bytes: 365352120,
      sha256:
          'e7c4e54ee4c4c47829cc6667d5d00ed8ea7bef1dcfeef0fce766f77752a2726c',
    ),
    AiModelFile(
      name: 'tokens.txt',
      url:
          'https://huggingface.co/csukuangfj/sherpa-onnx-omnilingual-asr-1600-languages-300M-ctc-int8-2025-11-12/resolve/6abf1ece20cd2308bdb7d13cd78ec1c44fa4c094/tokens.txt',
      bytes: 86423,
      sha256:
          'a7a044c52cb29cbe8b0dc1953e92cefd4ca16b0ed968177b6beab21f9a7d0b31',
    ),
  ],
);

class ModelDownloadProgress {
  const ModelDownloadProgress(this.received, this.total);
  final int received, total;
  double get fraction => total == 0 ? 0 : received / total;
}

class AiModelManager {
  AiModelManager({this.model = omnilingualAsrModel, HttpClient? client})
    : _client = client ?? HttpClient();
  final AiModelDescriptor model;
  final HttpClient _client;
  final _progress = StreamController<ModelDownloadProgress>.broadcast();
  Stream<ModelDownloadProgress> get progress => _progress.stream;
  bool _paused = false, _cancelled = false;

  Future<Directory> _directory() async {
    final root = await getApplicationSupportDirectory();
    return Directory(
      '${root.path}${Platform.pathSeparator}ai_models${Platform.pathSeparator}${model.id}',
    );
  }

  Future<String> getModelPath() async => (await _directory()).path;
  Future<String?> getInstalledVersion() async {
    final f = File(
      '${await getModelPath()}${Platform.pathSeparator}manifest.json',
    );
    if (!await f.exists()) return null;
    return (jsonDecode(await f.readAsString())
            as Map<String, dynamic>)['version']
        as String?;
  }

  Future<bool> verifyChecksum() async {
    final dir = await _directory();
    for (final part in model.files) {
      final file = File('${dir.path}${Platform.pathSeparator}${part.name}');
      if (!await file.exists() || await file.length() != part.bytes) {
        return false;
      }
      if ((await sha256.bind(file.openRead()).first).toString() !=
          part.sha256) {
        return false;
      }
    }
    return true;
  }

  Future<bool> isInstalled() async =>
      await getInstalledVersion() == model.version && await verifyChecksum();
  void pause() => _paused = true;
  Future<void> resume() async {
    _paused = false;
  }

  Future<void> download() async {
    _paused = false;
    _cancelled = false;
    final dir = await _directory();
    await dir.create(recursive: true);
    var completed = 0;
    for (final part in model.files) {
      await _downloadFile(part, dir, completed);
      completed += part.bytes;
    }
    if (!await verifyChecksum()) {
      await delete();
      throw const FormatException('Model checksum mismatch');
    }
    final manifest = File('${dir.path}${Platform.pathSeparator}manifest.json');
    await manifest.writeAsString(
      jsonEncode({
        'id': model.id,
        'version': model.version,
        'bytes': model.bytes,
      }),
      flush: true,
    );
  }

  Future<void> _downloadFile(
    AiModelFile part,
    Directory dir,
    int completed,
  ) async {
    final target = File('${dir.path}${Platform.pathSeparator}${part.name}');
    final temp = File('${target.path}.part');
    var offset = await temp.exists() ? await temp.length() : 0;
    if (offset > part.bytes) {
      await temp.delete();
      offset = 0;
    }
    while (offset < part.bytes) {
      while (_paused) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (_cancelled) {
        throw const HttpException('Model download cancelled');
      }
      final request = await _client.getUrl(Uri.parse(part.url));
      if (offset > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-');
      }
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok &&
          response.statusCode != HttpStatus.partialContent) {
        throw HttpException(
          'Model download HTTP ${response.statusCode}',
          uri: Uri.parse(part.url),
        );
      }
      final sink = temp.openWrite(
        mode: offset == 0 ? FileMode.writeOnly : FileMode.append,
      );
      try {
        await for (final chunk in response.timeout(
          const Duration(seconds: 20),
        )) {
          sink.add(chunk);
          offset += chunk.length;
          _progress.add(ModelDownloadProgress(completed + offset, model.bytes));
          if (_paused || _cancelled) break;
        }
      } on TimeoutException {
        // A mobile CDN connection can remain open without yielding bytes.
        // Close this response and resume from the persisted byte offset.
      }
      await sink.flush();
      await sink.close();
    }
    if ((await sha256.bind(temp.openRead()).first).toString() != part.sha256) {
      await temp.delete();
      throw FormatException('Checksum mismatch: ${part.name}');
    }
    await temp.rename(target.path);
  }

  Future<void> delete() async {
    _cancelled = true;
    final dir = await _directory();
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<void> dispose() async {
    _client.close(force: true);
    await _progress.close();
  }
}
