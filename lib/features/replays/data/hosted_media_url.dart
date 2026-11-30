import '../../../core/config/environment.dart';

/// Resolves only media hosted by the configured SmartDTM VOD site.
class HostedMediaUrl {
  const HostedMediaUrl._();

  static Uri? resolve(String? value, {String? siteUrl}) {
    final raw = value?.trim() ?? '';
    final site = Uri.tryParse(siteUrl ?? VodConfig.siteUrl);
    if (raw.isEmpty || site == null || site.scheme != 'https' || site.host.isEmpty) {
      return null;
    }
    final parsed = Uri.tryParse(raw);
    if (parsed == null || parsed.hasQuery || parsed.hasFragment ||
        parsed.userInfo.isNotEmpty) {
      return null;
    }
    final candidate = parsed.hasScheme
        ? parsed
        : site.resolve(raw.startsWith('/') ? raw : '/$raw');
    if (candidate.scheme != 'https' || candidate.host != site.host ||
        candidate.port != site.port || candidate.pathSegments.contains('..')) {
      return null;
    }
    return candidate;
  }

  static bool isReplay(Map<String, dynamic> row, {String? siteUrl}) {
    if (!{'SMARTDTM_HOSTED_REPLAY', 'SMARTDTM_HOSTED_VIDEO'}
        .contains(row['source_type'])) {
      return false;
    }
    final type = row['video_type'];
    if (type != 'mp4' && type != 'hls') {
      return false;
    }
    final media = resolve(row['video_url']?.toString(), siteUrl: siteUrl);
    if (media == null) {
      return false;
    }
    if (type == 'mp4' &&
        media.path == '/api/v1/media/replays/${row['id']}/stream') {
      return true;
    }
    final extension = type == 'mp4' ? '.mp4' : '.m3u8';
    if (!media.path.toLowerCase().endsWith(extension)) {
      return false;
    }
    final raw = '${row['video_url'] ?? ''}';
    if (media.path.startsWith('/uploads/replays/') ||
        raw.startsWith('/') || !Uri.parse(raw).hasScheme) {
      final tenant = int.tryParse('${row['tenant_id'] ?? ''}');
      return tenant != null && tenant > 0 &&
          media.path.startsWith('/uploads/replays/$tenant/');
    }
    return true;
  }
}
