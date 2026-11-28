class SubtitleSegment {
  const SubtitleSegment({
    required this.channelId,
    required this.sequence,
    required this.startMs,
    required this.endMs,
    required this.texts,
    this.sourceLanguage,
    this.createdAt,
  });
  final String channelId;
  final int sequence, startMs, endMs;
  final String? sourceLanguage;
  final DateTime? createdAt;
  final Map<String, String?> texts;

  String? textFor(String language) => texts[language]?.trim().isNotEmpty == true
      ? texts[language]
      : texts[sourceLanguage];

  factory SubtitleSegment.fromJson(Map<String, dynamic> json) {
    final rawTexts = json['texts'];
    return SubtitleSegment(
      channelId: json['channel_id']?.toString() ?? '',
      sequence: _integer(json['sequence']),
      startMs: _integer(json['start_ms']),
      endMs: _integer(json['end_ms']),
      sourceLanguage: json['source_language']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      texts: rawTexts is Map
          ? rawTexts.map(
              (key, value) => MapEntry(key.toString(), value?.toString()),
            )
          : const {},
    );
  }
  static int _integer(Object? value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;
}
