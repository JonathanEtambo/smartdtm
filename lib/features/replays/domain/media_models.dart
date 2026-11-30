import '../../../../core/localization/localized_text.dart';

enum VideoType { hls, mp4, localAsset }

enum MediaPurpose { live, replay, trailer, localDemo }

class SubtitleTrack {
  const SubtitleTrack({
    required this.languageCode,
    required this.label,
    required this.url,
    this.isDefault = false,
  });
  final String languageCode, label, url;
  final bool isDefault;
}

class AudioTrack {
  const AudioTrack({
    required this.languageCode,
    required this.label,
    this.url,
    this.isDefault = false,
  });
  final String languageCode, label;
  final String? url;
  final bool isDefault;
}

class Category {
  const Category({
    required this.id,
    required this.slug,
    required this.name,
    required this.description,
    required this.icon,
  });
  final String id, slug, icon;
  final LocalizedText name, description;
}

class Replay {
  const Replay({
    required this.id,
    required this.slug,
    required this.title,
    required this.shortDescription,
    required this.fullDescription,
    required this.videoUrl,
    required this.videoType,
    required this.categoryId,
    required this.categoryName,
    required this.presenter,
    required this.broadcastDate,
    required this.duration,
    required this.tags,
    this.thumbnailUrl = '',
    this.bannerUrl = '',
    this.publishedAt,
    this.seasonNumber,
    this.episodeNumber,
    this.viewCount = 0,
    this.isFeatured = false,
    this.isPopular = false,
    this.isPublished = true,
    this.isPremium = false,
    this.availableFrom,
    this.availableUntil,
    this.originalLanguage = 'fr',
    this.availableLanguages = const ['fr', 'en', 'ru'],
    this.subtitleTracks = const [],
    this.audioTracks = const [],
    this.channelId,
    this.programId,
    this.status = 'published',
    this.isVisible = true,
    this.downloadAllowed = false,
    this.expectedBytes,
    this.expectedSha256,
    this.mediaVersion,
    this.shareUrl,
    this.tenantId = 0,
  });
  final String id,
      slug,
      videoUrl,
      categoryId,
      presenter,
      thumbnailUrl,
      bannerUrl,
      originalLanguage;
  final String? shareUrl;
  final int tenantId;
  final LocalizedText title, shortDescription, fullDescription, categoryName;
  final VideoType videoType;
  final DateTime broadcastDate;
  final DateTime? publishedAt, availableFrom, availableUntil;
  final Duration duration;
  final int? seasonNumber, episodeNumber;
  final int viewCount;
  final bool isFeatured, isPopular, isPublished, isPremium;
  final List<String> availableLanguages;
  final List<SubtitleTrack> subtitleTracks;
  final List<AudioTrack> audioTracks;
  final List<LocalizedText> tags;
  final int? channelId, programId;
  final String status;
  final bool isVisible;
  final bool downloadAllowed;
  final int? expectedBytes;
  final String? expectedSha256, mediaVersion;
}

class Program {
  const Program({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.presenter,
    required this.start,
    required this.end,
    this.replayId,
    this.channelId,
    this.imageUrl,
    this.type,
    this.status = 'scheduled',
  });
  final String id, presenter;
  final LocalizedText title, description, category;
  final DateTime start, end;
  final String? replayId;
  final int? channelId;
  final String? imageUrl, type;
  final String status;
  bool get isLive {
    final now = DateTime.now();
    return now.isAfter(start) && now.isBefore(end);
  }

  bool get isUpcoming => DateTime.now().isBefore(start);

  factory Program.fromJson(Map<String, dynamic> json) {
    LocalizedText text(Object? value, [String fallback = '']) {
      if (value is Map) {
        return LocalizedText(value.map((k, v) => MapEntry('$k', '$v')));
      }
      final plain = value?.toString() ?? fallback;
      return LocalizedText({'fr': plain, 'en': plain, 'ru': plain});
    }

    final start = DateTime.tryParse(
      json['starts_at']?.toString() ?? json['start_at']?.toString() ?? '',
    );
    final end = DateTime.tryParse(
      json['ends_at']?.toString() ?? json['end_at']?.toString() ?? '',
    );
    return Program(
      id: json['id']?.toString() ?? '',
      channelId: (json['channel_id'] as num?)?.toInt(),
      title: text(json['title'], json['presenter']?.toString() ?? 'Programme'),
      description: text(json['description']),
      category: text(json['category_name']),
      presenter: json['presenter']?.toString() ?? '',
      start: start ?? DateTime.fromMillisecondsSinceEpoch(0),
      end: end ?? start ?? DateTime.fromMillisecondsSinceEpoch(0),
      imageUrl: json['image_url']?.toString() ?? json['thumbnail']?.toString(),
      type: json['type']?.toString(),
      status: json['status']?.toString() ?? 'unknown',
      replayId: json['replay_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'channel_id': channelId,
    'title': title.values,
    'description': description.values,
    'category_name': category.values,
    'presenter': presenter,
    'start_at': start.toIso8601String(),
    'end_at': end.toIso8601String(),
    'image_url': imageUrl,
    'type': type,
    'status': status,
    'replay_id': replayId,
  };
}
