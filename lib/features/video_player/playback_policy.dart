class PlaybackPolicy {
  const PlaybackPolicy._();
  static const completionThreshold = 0.9;
  static bool isCompleted(Duration position, Duration duration) =>
      duration > Duration.zero &&
      position.inMilliseconds / duration.inMilliseconds >= completionThreshold;
}
