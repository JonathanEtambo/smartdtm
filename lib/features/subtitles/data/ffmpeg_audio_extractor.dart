import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path_provider/path_provider.dart';

class AudioChunk {
  const AudioChunk({
    required this.file,
    required this.start,
    required this.duration,
    required this.networkBytes,
  });
  final File file;
  final Duration start, duration;
  final int networkBytes;
}

abstract interface class AudioExtractor {
  Stream<AudioChunk> extract(
    String hlsUrl, {
    Map<String, String> headers = const {},
  });
  Future<void> stop();
}

class FfmpegAudioExtractor implements AudioExtractor {
  FfmpegAudioExtractor({this.chunkDuration = const Duration(seconds: 4)});
  final Duration chunkDuration;
  bool _stopped = true;
  int? _sessionId;

  static String _quote(String value) => "'${value.replaceAll("'", "'\\''")}'";
  static String _headerArgs(Map<String, String> headers) =>
      headers.entries.map((e) => '${e.key}: ${e.value}\\r\\n').join();

  @override
  Stream<AudioChunk> extract(
    String hlsUrl, {
    Map<String, String> headers = const {},
  }) async* {
    _stopped = false;
    final cache = await getTemporaryDirectory();
    var sequence = 0;
    while (!_stopped) {
      final output = File(
        '${cache.path}${Platform.pathSeparator}chbp_asr_$sequence.wav',
      );
      if (await output.exists()) await output.delete();
      final header = headers.isEmpty
          ? ''
          : '-headers ${_quote(_headerArgs(headers))} ';
      final command =
          '-nostdin -loglevel warning $header-i ${_quote(hlsUrl)} -t ${chunkDuration.inMilliseconds / 1000} '
          '-vn -ac 1 -ar 16000 -c:a pcm_s16le -y ${_quote(output.path)}';
      final session = await FFmpegKit.execute(command);
      _sessionId = session.getSessionId();
      final code = await session.getReturnCode();
      _sessionId = null;
      if (_stopped) break;
      if (!ReturnCode.isSuccess(code) || !await output.exists()) {
        final logs = await session.getAllLogsAsString();
        throw StateError('Embedded FFmpeg failed: $logs');
      }
      final bytes = await output.length();
      yield AudioChunk(
        file: output,
        start: Duration(milliseconds: sequence * chunkDuration.inMilliseconds),
        duration: chunkDuration,
        networkBytes: bytes,
      );
      sequence++;
    }
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    final id = _sessionId;
    if (id != null) await FFmpegKit.cancel(id);
  }
}
