import 'tenant_config.dart';

class AppConfig {
  const AppConfig._();
  static const defaultLocale = TenantConfig.defaultLanguage;
  static const preferencesPrefix = 'smartdtm.';
  static const isFlutterTest = bool.fromEnvironment('FLUTTER_TEST');
  static const enableChannelSearch = bool.fromEnvironment(
    'ENABLE_CHANNEL_SEARCH',
    defaultValue: true,
  );
  static const enableChannelFilters = bool.fromEnvironment(
    'ENABLE_CHANNEL_FILTERS',
    defaultValue: true,
  );
  static const enableRealtime = bool.fromEnvironment(
    'ENABLE_REALTIME',
    defaultValue: false,
  );
  static const enableReactions = bool.fromEnvironment(
    'ENABLE_REACTIONS',
    defaultValue: true,
  );
  static const enableNativeSubtitles = bool.fromEnvironment(
    'ENABLE_NATIVE_SUBTITLES',
    defaultValue: true,
  );
  static const enableAiSubtitles = bool.fromEnvironment(
    'ENABLE_AI_SUBTITLES',
    defaultValue: true,
  );
  static const realtimeUrl = String.fromEnvironment('SMARTDTM_REALTIME_URL');
  static const useRemoteSubtitleEngine = bool.fromEnvironment(
    'USE_REMOTE_SUBTITLE_ENGINE',
    defaultValue: false,
  );
  static const subtitleApiBaseUrl = String.fromEnvironment(
    'SUBTITLE_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
  static const subtitleWsBaseUrl = String.fromEnvironment(
    'SUBTITLE_WS_BASE_URL',
    defaultValue: 'ws://10.0.2.2:8000',
  );
  static const subtitleDefaultSourceLanguage = String.fromEnvironment(
    'SUBTITLE_SOURCE_LANGUAGE',
    defaultValue: 'fr',
  );
}
