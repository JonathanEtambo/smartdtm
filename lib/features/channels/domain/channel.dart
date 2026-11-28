import '../../../core/network/media_url_resolver.dart';
import 'package:flutter/foundation.dart';
import '../../replays/domain/media_models.dart';

class Channel {
  const Channel({
    required this.id,
    required this.name,
    required this.slug,
    required this.streamUrl,
    required this.status,
    this.description = '',
    this.logoUrl,
    this.coverUrl,
    this.streamType = 'hls',
    this.sourceType = 'owned',
    this.provider = 'chbp',
    this.externalId,
    this.httpHeaders = const {},
    this.countryCode,
    this.language,
    this.category,
    this.categoryName,
    this.isFeatured = false,
    this.isVisible = true,
    this.currentProgram,
    this.nextProgram,
  });

  final int id;
  final String name,
      slug,
      streamUrl,
      status,
      description,
      streamType,
      sourceType;
  final String provider;
  final String? externalId;
  final Map<String, String> httpHeaders;
  final String? logoUrl,
      coverUrl,
      countryCode,
      language,
      category,
      categoryName;
  final bool isVisible, isFeatured;
  final Program? currentProgram, nextProgram;

  String get stableId =>
      provider == 'chbp' ? 'chbp:$id' : '$provider:${externalId ?? slug}';

  bool get isLive =>
      isVisible &&
      streamUrl.isNotEmpty &&
      {'live', 'online', 'published'}.contains(status.toLowerCase());
  bool get isOnline => isLive;
  bool get isMaintenance => status.toLowerCase() == 'maintenance';

  factory Channel.fromJson(Map<String, dynamic> json) {
    final slug = json['slug']?.toString().trim() ?? '';
    final rawId = json['id'];
    final channel = Channel(
      id: rawId is num ? rawId.toInt() : int.tryParse('$rawId') ?? 0,
      name: json['name']?.toString().trim().isNotEmpty == true
          ? json['name'].toString().trim()
          : slug,
      slug: slug,
      streamUrl: MediaUrlResolver.normalize(json['stream_url']?.toString()),
      status: json['status']?.toString().toLowerCase() ?? 'unknown',
      description: json['description']?.toString() ?? '',
      logoUrl: _optionalUrl(json['logo_url']),
      coverUrl: _optionalUrl(json['cover_url']),
      streamType: json['stream_type']?.toString().toLowerCase() ?? 'hls',
      sourceType: json['source_type']?.toString().toLowerCase() ?? 'owned',
      provider: json['provider']?.toString().toLowerCase() ?? 'chbp',
      externalId: json['external_id']?.toString(),
      httpHeaders: _headers(json['http_headers']),
      countryCode: json['country_code']?.toString().toUpperCase(),
      language: json['language']?.toString().toLowerCase(),
      category: json['category']?.toString(),
      categoryName: json['category_name']?.toString(),
      isFeatured: _bool(json['is_featured'], fallback: false),
      isVisible: _bool(json['is_visible'], fallback: true),
      currentProgram: _program(json['current_program']),
      nextProgram: _program(json['next_program']),
    );
    if (kDebugMode) {
      debugPrint(
        'CHBP channel API: slug=${channel.slug} status=${channel.status} '
        'is_live=${json['is_live']} stream_url=${channel.streamUrl}',
      );
    }
    return channel;
  }

  Channel copyWith({Program? currentProgram, Program? nextProgram}) => Channel(
    id: id,
    name: name,
    slug: slug,
    streamUrl: streamUrl,
    status: status,
    description: description,
    logoUrl: logoUrl,
    coverUrl: coverUrl,
    streamType: streamType,
    sourceType: sourceType,
    provider: provider,
    externalId: externalId,
    httpHeaders: httpHeaders,
    countryCode: countryCode,
    language: language,
    category: category,
    categoryName: categoryName,
    isFeatured: isFeatured,
    isVisible: isVisible,
    currentProgram: currentProgram ?? this.currentProgram,
    nextProgram: nextProgram ?? this.nextProgram,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'slug': slug,
    'stream_url': streamUrl,
    'stream_type': streamType,
    'source_type': sourceType,
    'provider': provider,
    'external_id': externalId,
    'http_headers': httpHeaders,
    'country_code': countryCode,
    'language': language,
    'category': category,
    'category_name': categoryName,
    'is_featured': isFeatured,
    'status': status,
    'description': description,
    'logo_url': logoUrl,
    'cover_url': coverUrl,
    'is_visible': isVisible,
    'current_program': currentProgram?.toJson(),
    'next_program': nextProgram?.toJson(),
  };

  static Program? _program(Object? value) =>
      value is Map ? Program.fromJson(value.cast<String, dynamic>()) : null;
  static String? _optionalUrl(Object? value) {
    final result = MediaUrlResolver.normalize(value?.toString());
    return result.isEmpty ? null : result;
  }

  static bool _bool(Object? value, {required bool fallback}) => switch (value) {
    bool v => v,
    num v => v != 0,
    String v => !{'0', 'false', 'no'}.contains(v.toLowerCase()),
    _ => fallback,
  };
  static Map<String, String> _headers(Object? value) => value is Map
      ? value.map((key, value) => MapEntry(key.toString(), value.toString()))
      : const {};
}
