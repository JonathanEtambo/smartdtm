import '../../../../core/localization/localized_text.dart';
import '../../../../core/config/environment.dart';
import '../../../../core/network/media_url_resolver.dart';
import 'hosted_media_url.dart';
import '../domain/media_models.dart';

class ReplayDto {
  const ReplayDto(this.json);
  final Map<String, dynamic> json;
  int? get _outputBytes => switch (json['output_file_bytes']) {
    num value => value.toInt(),
    String value => int.tryParse(value),
    _ => null,
  };
  bool get _downloadReady =>
      (json['download_allowed'] == true ||
          json['download_allowed'] == 1 ||
          json['download_allowed'] == '1') &&
      json['video_type'] == 'mp4' &&
      (_outputBytes ?? 0) > 0 &&
      RegExp(r'^[a-f0-9]{64}$').hasMatch('${json['output_sha256'] ?? ''}') &&
      '${json['media_version'] ?? ''}'.isNotEmpty;
  LocalizedText _text(Object? value) {
    if (value is Map) {
      return LocalizedText(
        value.map((k, v) => MapEntry(k.toString(), v.toString())),
      );
    }
    final plain = value?.toString() ?? '';
    return LocalizedText({'fr': plain, 'en': plain, 'ru': plain});
  }

  Replay toDomain() => Replay(
    id: json['id'].toString(),
    slug: json['slug']?.toString() ?? '',
    title: _text(json['title']),
    shortDescription: _text(json['short_description']),
    fullDescription: _text(json['full_description']),
    videoUrl: HostedMediaUrl.resolve(json['video_url']?.toString())?.toString() ?? '',
    videoType: switch (json['video_type']) {
      'hls' => VideoType.hls,
      'localAsset' => VideoType.localAsset,
      _ => VideoType.mp4,
    },
    categoryId: json['category_id']?.toString() ?? '',
    categoryName: _text(json['category_name']),
    presenter: json['presenter']?.toString() ?? '',
    broadcastDate:
        DateTime.tryParse(
          json['broadcast_date']?.toString() ??
              json['broadcast_at']?.toString() ??
              json['published_at']?.toString() ??
              '',
        ) ??
        DateTime.fromMillisecondsSinceEpoch(0),
    duration: Duration(
      seconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
    ),
    tags: ((json['tags'] as List?) ?? const []).map(_text).toList(),
    thumbnailUrl: MediaUrlResolver.normalize(
      json['thumbnail_url']?.toString() ?? json['thumbnail']?.toString(),
      config: ApiConfig(baseUrl: '${VodConfig.siteUrl}/api/v1'),
    ),
    bannerUrl: MediaUrlResolver.normalize(
      json['banner_url']?.toString() ?? json['banner']?.toString(),
      config: ApiConfig(baseUrl: '${VodConfig.siteUrl}/api/v1'),
    ),
    publishedAt: DateTime.tryParse(json['published_at']?.toString() ?? ''),
    viewCount: int.tryParse('${json['view_count'] ?? 0}') ?? 0,
    channelId: (json['channel_id'] as num?)?.toInt(),
    programId: (json['program_id'] as num?)?.toInt(),
    status: json['status']?.toString() ?? 'unknown',
    isVisible: json['is_visible'] != false && json['is_visible'] != 0,
    downloadAllowed: _downloadReady,
    expectedBytes: _outputBytes,
    expectedSha256: json['output_sha256']?.toString(),
    mediaVersion: json['media_version']?.toString(),
    shareUrl: HostedMediaUrl.resolve(json['share_url']?.toString())?.toString(),
    tenantId: (json['tenant_id'] as num?)?.toInt() ?? 0,
  );
}
