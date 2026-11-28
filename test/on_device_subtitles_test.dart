import 'package:chbp_connect/features/subtitles/data/ai_model_manager.dart';
import 'package:chbp_connect/features/subtitles/domain/subtitle_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ASR model manifest is immutable, HTTPS and checksum pinned', () {
    expect(omnilingualAsrModel.bytes, 365438543);
    expect(omnilingualAsrModel.version, contains('6abf1ece'));
    for (final file in omnilingualAsrModel.files) {
      expect(Uri.parse(file.url).scheme, 'https');
      expect(file.sha256, matches(RegExp(r'^[a-f0-9]{64}$')));
    }
  });

  test('transcription milestone never pretends to translate', () async {
    const service = SourceTextTranslationService();
    expect(service.supports(source: 'ln', target: 'ln'), isTrue);
    expect(service.supports(source: 'ln', target: 'fr'), isFalse);
    expect(
      () => service.translate('Mbote', source: 'ln', target: 'fr'),
      throwsUnsupportedError,
    );
  });

  test('RTF is processing time divided by audio duration', () {
    const metrics = SubtitleEngineMetrics(
      audioDuration: Duration(seconds: 4),
      asrLatency: Duration(milliseconds: 1500),
    );
    expect(metrics.realTimeFactor, 0.375);
  });
}
