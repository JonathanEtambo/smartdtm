import 'dart:async';
import 'dart:io';

import '../../realtime/domain/realtime_models.dart';
import '../domain/subtitle_engine.dart';
import 'ai_model_manager.dart';
import 'ffmpeg_audio_extractor.dart';
import 'on_device_asr_service.dart';

class OnDeviceAiSubtitleEngine implements SubtitleEngine {
  OnDeviceAiSubtitleEngine({
    required this.channelId,
    required this.hlsUrl,
    required this.sourceLanguage,
    this.headers = const {},
    AiModelManager? modelManager,
    AudioExtractor? audioExtractor,
    OnDeviceAsrService? asr,
    OnDeviceTranslationService? translation,
  }) : modelManager = modelManager ?? AiModelManager(),
       audioExtractor = audioExtractor ?? FfmpegAudioExtractor(),
       asr = asr ?? SherpaOnDeviceAsrService(),
       translation = translation ?? const SourceTextTranslationService();

  final String channelId, hlsUrl, sourceLanguage;
  final Map<String, String> headers;
  final AiModelManager modelManager;
  final AudioExtractor audioExtractor;
  final OnDeviceAsrService asr;
  final OnDeviceTranslationService translation;
  final _segments = StreamController<SubtitleSegment>.broadcast();
  final _metrics = StreamController<SubtitleEngineMetrics>.broadcast();
  StreamSubscription<AudioChunk>? _audio;
  SubtitleEngineState _state = SubtitleEngineState.idle;
  String _targetLanguage = '';
  int _sequence = 0, _dropped = 0, _bytes = 0;
  bool _processing = false;

  @override
  Stream<SubtitleSegment> get segments => _segments.stream;
  @override
  Stream<SubtitleEngineMetrics> get metrics => _metrics.stream;
  @override
  SubtitleEngineState get state => _state;

  @override
  Future<void> start({required String targetLanguage}) async {
    if (_state == SubtitleEngineState.running) {
      return;
    }
    if (!await modelManager.isInstalled()) {
      throw StateError('ASR model is not installed');
    }
    if (!translation.supports(source: sourceLanguage, target: targetLanguage)) {
      throw UnsupportedError(
        'Translation $sourceLanguage-$targetLanguage is not installed',
      );
    }
    _state = SubtitleEngineState.preparing;
    final path = await modelManager.getModelPath();
    await asr.load(
      modelPath: '$path${Platform.pathSeparator}model.int8.onnx',
      tokensPath: '$path${Platform.pathSeparator}tokens.txt',
    );
    _targetLanguage = targetLanguage;
    _state = SubtitleEngineState.running;
    _audio = audioExtractor
        .extract(hlsUrl, headers: headers)
        .listen(_accept, onError: (_) => _state = SubtitleEngineState.failed);
  }

  void _accept(AudioChunk chunk) {
    // A live stream must remain current: capacity is one in-flight chunk.
    if (_processing) {
      _dropped++;
      unawaited(chunk.file.delete());
      return;
    }
    _processing = true;
    unawaited(_process(chunk).whenComplete(() => _processing = false));
  }

  Future<void> _process(AudioChunk chunk) async {
    try {
      final result = await asr.transcribeWav(chunk.file);
      _bytes += chunk.networkBytes;
      if (result.text.isNotEmpty && _state == SubtitleEngineState.running) {
        final translationWatch = Stopwatch()..start();
        final text = await translation.translate(
          result.text,
          source: sourceLanguage,
          target: _targetLanguage,
        );
        translationWatch.stop();
        _segments.add(
          SubtitleSegment(
            channelId: channelId,
            sequence: _sequence++,
            startMs: chunk.start.inMilliseconds,
            endMs: (chunk.start + chunk.duration).inMilliseconds,
            language: _targetLanguage,
            text: text,
            source: 'on_device_ai',
          ),
        );
        _metrics.add(
          SubtitleEngineMetrics(
            audioDuration: chunk.duration,
            asrLatency: result.latency,
            translationLatency: translationWatch.elapsed,
            droppedChunks: _dropped,
            extractedBytes: _bytes,
          ),
        );
      }
    } finally {
      if (await chunk.file.exists()) await chunk.file.delete();
    }
  }

  @override
  Future<void> changeTargetLanguage(String language) async {
    if (!translation.supports(source: sourceLanguage, target: language)) {
      throw UnsupportedError(
        'Translation $sourceLanguage-$language is not installed',
      );
    }
    _targetLanguage = language;
  }

  @override
  Future<void> stop() async {
    _state = SubtitleEngineState.stopped;
    await audioExtractor.stop();
    await _audio?.cancel();
    _audio = null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await asr.dispose();
    await translation.dispose();
    await modelManager.dispose();
    await _segments.close();
    await _metrics.close();
  }
}
