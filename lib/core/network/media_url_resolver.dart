import '../config/environment.dart';

class MediaUrlResolver {
  const MediaUrlResolver._();

  static Uri? resolve(String? value, {ApiConfig? config}) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) return null;
    final parsed = Uri.tryParse(raw);
    if (parsed == null) return null;
    if (parsed.hasScheme) {
      if (!{'http', 'https'}.contains(parsed.scheme) || parsed.host.isEmpty) {
        return null;
      }
      if (parsed.host.endsWith('.trycloudflare.com') &&
          parsed.path.toLowerCase().endsWith('.m3u8') &&
          parsed.queryParameters['cookieCheck'] != '1') {
        return parsed.replace(
          queryParameters: {...parsed.queryParameters, 'cookieCheck': '1'},
        );
      }
      return parsed;
    }
    final api = Uri.parse(
      (config ?? ApiConfig.forEnvironment(activeEnvironment)).baseUrl,
    );
    return Uri(
      scheme: api.scheme,
      host: api.host,
      port: api.hasPort ? api.port : null,
    ).resolve(raw.startsWith('/') ? raw : '/$raw');
  }

  static String normalize(String? value, {ApiConfig? config}) =>
      resolve(value, config: config)?.toString() ?? '';
}
