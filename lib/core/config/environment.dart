enum AppEnvironment { mock, local, development, production }

class ApiConfig {
  const ApiConfig({
    required this.baseUrl,
    this.connectTimeout = const Duration(seconds: 10),
    this.receiveTimeout = const Duration(seconds: 20),
  });
  final String baseUrl;
  final Duration connectTimeout, receiveTimeout;
  static const _overrideUrl = String.fromEnvironment('SMARTDTM_API_BASE_URL');
  static ApiConfig forEnvironment(AppEnvironment environment) {
    if (_overrideUrl.isNotEmpty) return const ApiConfig(baseUrl: _overrideUrl);
    return switch (environment) {
      AppEnvironment.mock => const ApiConfig(baseUrl: 'mock://local'),
      AppEnvironment.local => const ApiConfig(
        baseUrl: 'http://10.0.2.2:8080/api/v1',
      ),
      AppEnvironment.development => const ApiConfig(baseUrl: ''),
      AppEnvironment.production => const ApiConfig(baseUrl: ''),
    };
  }
}

/// The VOD catalogue is deployed independently from the SmartDTM client API.
/// An empty value deliberately shows an unavailable catalogue until its API
/// has been verified and configured.
class VodConfig {
  const VodConfig._();
  static const siteUrl = String.fromEnvironment(
    'SMARTDTM_VOD_SITE_URL',
    defaultValue: 'https://live.fermekilo6.com',
  );
  static const apiBaseUrl = String.fromEnvironment('SMARTDTM_VOD_API_BASE_URL');
}

const _environmentName = String.fromEnvironment(
  'APP_ENV',
  defaultValue: 'production',
);
AppEnvironment get activeEnvironment =>
    AppEnvironment.values
        .where((e) => e.name == _environmentName)
        .firstOrNull ??
    AppEnvironment.mock;
