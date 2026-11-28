enum MediaPlayerStatus {
  initial,
  loading,
  playing,
  buffering,
  paused,
  offline,
  error,
  retrying,
}

class LivePlaybackStateMachine {
  MediaPlayerStatus status = MediaPlayerStatus.initial;
  int retryCount = 0;
  static const retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 6),
  ];
  int get maximumRetryCount => retryDelays.length;
  void start() {
    status = retryCount == 0
        ? MediaPlayerStatus.loading
        : MediaPlayerStatus.retrying;
  }

  void ready({required bool playing}) {
    status = playing ? MediaPlayerStatus.playing : MediaPlayerStatus.paused;
  }

  void buffering() => status = MediaPlayerStatus.buffering;
  void offline() => status = MediaPlayerStatus.offline;
  Duration? failed() {
    if (retryCount >= maximumRetryCount) {
      status = MediaPlayerStatus.error;
      return null;
    }
    final delay = retryDelays[retryCount];
    retryCount++;
    status = MediaPlayerStatus.retrying;
    return delay;
  }

  void reset() {
    retryCount = 0;
    status = MediaPlayerStatus.initial;
  }
}
