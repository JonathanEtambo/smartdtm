import 'dart:io';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

class AsrResult {
  const AsrResult({
    required this.text,
    required this.language,
    required this.latency,
  });
  final String text, language;
  final Duration latency;
}

abstract interface class OnDeviceAsrService {
  Future<void> load({required String modelPath, required String tokensPath});
  Future<AsrResult> transcribeWav(File file);
  Future<void> dispose();
}

class SherpaOnDeviceAsrService implements OnDeviceAsrService {
  sherpa.OfflineRecognizer? _recognizer;
  bool _bindingsInitialized = false;

  @override
  Future<void> load({
    required String modelPath,
    required String tokensPath,
  }) async {
    if (_recognizer != null) return;
    if (!_bindingsInitialized) {
      sherpa.initBindings();
      _bindingsInitialized = true;
    }
    _recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        feat: const sherpa.FeatureConfig(sampleRate: 16000, featureDim: 80),
        model: sherpa.OfflineModelConfig(
          omnilingual: sherpa.OfflineOmnilingualAsrCtcModelConfig(
            model: modelPath,
          ),
          tokens: tokensPath,
          numThreads: 2,
          debug: false,
        ),
      ),
    );
  }

  @override
  Future<AsrResult> transcribeWav(File file) async {
    final recognizer = _recognizer;
    if (recognizer == null) throw StateError('ASR model is not loaded');
    final samples = await _readPcm16Wav(file);
    final watch = Stopwatch()..start();
    final stream = recognizer.createStream();
    try {
      stream.acceptWaveform(samples: samples, sampleRate: 16000);
      recognizer.decode(stream);
      final result = recognizer.getResult(stream);
      watch.stop();
      return AsrResult(
        text: result.text.trim(),
        language: result.lang,
        latency: watch.elapsed,
      );
    } finally {
      stream.free();
    }
  }

  static Future<Float32List> _readPcm16Wav(File file) async {
    final bytes = await file.readAsBytes();
    if (bytes.length < 44 ||
        String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') {
      throw const FormatException('Expected a PCM WAV file');
    }
    var offset = 12, dataOffset = -1, dataLength = 0;
    final view = ByteData.sublistView(bytes);
    while (offset + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final length = view.getUint32(offset + 4, Endian.little);
      if (id == 'data') {
        dataOffset = offset + 8;
        dataLength = length;
        break;
      }
      offset += 8 + length + (length.isOdd ? 1 : 0);
    }
    if (dataOffset < 0 || dataOffset + dataLength > bytes.length) {
      throw const FormatException('WAV data chunk missing');
    }
    final result = Float32List(dataLength ~/ 2);
    for (var i = 0; i < result.length; i++) {
      result[i] = view.getInt16(dataOffset + i * 2, Endian.little) / 32768.0;
    }
    return result;
  }

  @override
  Future<void> dispose() async {
    _recognizer?.free();
    _recognizer = null;
  }
}
