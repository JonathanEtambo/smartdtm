enum LiveReaction { like, dislike }

class RealtimeState {
  const RealtimeState({
    this.connected = false,
    this.viewerCount,
    this.likes = 0,
    this.dislikes = 0,
    this.reaction,
    this.subtitleText,
    this.subtitleLanguage,
  });
  final bool connected;
  final int? viewerCount;
  final int likes, dislikes;
  final LiveReaction? reaction;
  final String? subtitleText, subtitleLanguage;
  RealtimeState copyWith({
    bool? connected,
    int? viewerCount,
    int? likes,
    int? dislikes,
    LiveReaction? reaction,
    bool clearReaction = false,
    String? subtitleText,
    String? subtitleLanguage,
    bool clearSubtitle = false,
  }) => RealtimeState(
    connected: connected ?? this.connected,
    viewerCount: viewerCount ?? this.viewerCount,
    likes: likes ?? this.likes,
    dislikes: dislikes ?? this.dislikes,
    reaction: clearReaction ? null : reaction ?? this.reaction,
    subtitleText: clearSubtitle ? null : subtitleText ?? this.subtitleText,
    subtitleLanguage: subtitleLanguage ?? this.subtitleLanguage,
  );
}

class SubtitleSegment {
  const SubtitleSegment({
    required this.channelId,
    required this.sequence,
    required this.startMs,
    required this.endMs,
    required this.language,
    required this.text,
    required this.source,
  });
  final String channelId, language, text, source;
  final int sequence, startMs, endMs;
  factory SubtitleSegment.fromJson(Map<String, dynamic> json) =>
      SubtitleSegment(
        channelId: '${json['channel_id']}',
        sequence: (json['sequence'] as num?)?.toInt() ?? 0,
        startMs: (json['start_ms'] as num?)?.toInt() ?? 0,
        endMs: (json['end_ms'] as num?)?.toInt() ?? 0,
        language: '${json['language']}',
        text: '${json['text']}',
        source: '${json['source'] ?? 'chbp_generated'}',
      );
}
