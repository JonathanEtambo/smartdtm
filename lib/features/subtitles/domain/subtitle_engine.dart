import '../../realtime/domain/realtime_models.dart';

enum SubtitleEngineState {
  idle,
  preparing,
  running,
  stopped,
  unavailable,
  failed,
}

class SubtitleEngineMetrics {
  const SubtitleEngineMetrics({
    this.audioDuration = Duration.zero,
    this.asrLatency = Duration.zero,
    this.translationLatency = Duration.zero,
    this.droppedChunks = 0,
    this.extractedBytes = 0,
  });

  final Duration audioDuration, asrLatency, translationLatency;
  final int droppedChunks, extractedBytes;
  double get realTimeFactor => audioDuration.inMicroseconds == 0
      ? 0
      : asrLatency.inMicroseconds / audioDuration.inMicroseconds;
}

abstract interface class SubtitleEngine {
  Stream<SubtitleSegment> get segments;
  Stream<SubtitleEngineMetrics> get metrics;
  SubtitleEngineState get state;
  Future<void> start({required String targetLanguage});
  Future<void> changeTargetLanguage(String language);
  Future<void> stop();
  Future<void> dispose();
}

abstract interface class OnDeviceTranslationService {
  bool supports({required String source, required String target});
  Future<String> translate(
    String text, {
    required String source,
    required String target,
  });
  Future<void> dispose();
}

/// Used by the transcription-only milestone. It never calls a network API.
class SourceTextTranslationService implements OnDeviceTranslationService {
  const SourceTextTranslationService();
  @override
  bool supports({required String source, required String target}) =>
      source == target;
  @override
  Future<String> translate(
    String text, {
    required String source,
    required String target,
  }) async {
    if (!supports(source: source, target: target)) {
      throw UnsupportedError(
        'On-device translation model $source-$target is not installed',
      );
    }
    return text;
  }

  @override
  Future<void> dispose() async {}
}
