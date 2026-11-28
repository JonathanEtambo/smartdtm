import 'subtitle_segment.dart';

enum SubtitleMode { remoteEngine, legacy, disabled }

enum SubtitleConnectionState {
  connected,
  connecting,
  reconnecting,
  disconnected,
  error,
}

abstract class SubtitleRepository {
  Stream<SubtitleSegment> get segments;
  Stream<SubtitleConnectionState> get connections;
  Future<void> start({
    required String channelId,
    required String streamUrl,
    String sourceLanguage = 'auto',
  });
  Future<void> stop();
  Future<void> dispose();
}
