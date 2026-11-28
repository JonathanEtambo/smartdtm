import 'environment.dart';

abstract final class StreamConfig {
  static const androidEmulatorHlsUrl =
      'http://10.0.2.2:8888/live/TV/index.m3u8';
  static const physicalDeviceHlsUrl =
      'http://192.168.0.128:8888/live/TV/index.m3u8';
  static const localWebPlayerUrl = 'http://192.168.0.128:8888/live/TV/';
  // Remote stream URLs always come from the public API.
  static const developmentHlsUrl = '';
  static const productionHlsUrl = '';
  static bool isHlsPlaylist(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        {'http', 'https'}.contains(uri.scheme) &&
        uri.host.isNotEmpty &&
        uri.path.toLowerCase().endsWith('/index.m3u8');
  }
}

enum LocalStreamingTarget { androidEmulator, physicalDevice }

abstract final class LocalStreamSettings {
  static const target = LocalStreamingTarget.physicalDevice;
  static String resolve(LocalStreamingTarget value) => switch (value) {
    LocalStreamingTarget.androidEmulator => StreamConfig.androidEmulatorHlsUrl,
    LocalStreamingTarget.physicalDevice => StreamConfig.physicalDeviceHlsUrl,
  };
  static String get liveUrl => resolve(target);
}

class StreamEnvironmentConfig {
  const StreamEnvironmentConfig({required this.liveHlsUrl});
  final String liveHlsUrl;
  static StreamEnvironmentConfig forEnvironment(AppEnvironment environment) =>
      switch (environment) {
        AppEnvironment.mock => const StreamEnvironmentConfig(
          liveHlsUrl: StreamConfig.androidEmulatorHlsUrl,
        ),
        AppEnvironment.local => StreamEnvironmentConfig(
          liveHlsUrl: LocalStreamSettings.liveUrl,
        ),
        AppEnvironment.development => const StreamEnvironmentConfig(
          liveHlsUrl: StreamConfig.developmentHlsUrl,
        ),
        AppEnvironment.production => const StreamEnvironmentConfig(
          liveHlsUrl: StreamConfig.productionHlsUrl,
        ),
      };
}

class MediaMtxConfig {
  const MediaMtxConfig({
    required this.hlsBaseUri,
    this.webrtcBaseUri,
    this.retryDelay = const Duration(seconds: 2),
    this.maximumRetryCount = 3,
  });
  final Uri hlsBaseUri;
  final Uri? webrtcBaseUri;
  final Duration retryDelay;
  final int maximumRetryCount;
  Uri hls(String streamName) => hlsBaseUri.resolve('$streamName/index.m3u8');
  Uri? webrtc(String streamName) => webrtcBaseUri?.resolve(streamName);
}
