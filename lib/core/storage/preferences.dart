import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(),
);

class AppSettings {
  const AppSettings({
    required this.locale,
    required this.themeMode,
    required this.onboarded,
  });
  final Locale locale;
  final ThemeMode themeMode;
  final bool onboarded;
  AppSettings copyWith({
    Locale? locale,
    ThemeMode? themeMode,
    bool? onboarded,
  }) => AppSettings(
    locale: locale ?? this.locale,
    themeMode: themeMode ?? this.themeMode,
    onboarded: onboarded ?? this.onboarded,
  );
}

class SettingsNotifier extends Notifier<AppSettings> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  @override
  AppSettings build() {
    final language = _prefs.getString('smartdtm.language') ?? 'fr';
    final theme =
        ThemeMode.values
            .where((v) => v.name == _prefs.getString('smartdtm.theme'))
            .firstOrNull ??
        ThemeMode.system;
    return AppSettings(
      locale: Locale(language),
      themeMode: theme,
      onboarded: _prefs.getBool('smartdtm.onboarded') ?? false,
    );
  }

  Future<void> setLocale(String code) async {
    await _prefs.setString('smartdtm.language', code);
    state = state.copyWith(locale: Locale(code));
  }

  Future<void> setTheme(ThemeMode mode) async {
    await _prefs.setString('smartdtm.theme', mode.name);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> finishOnboarding() async {
    await _prefs.setBool('smartdtm.onboarded', true);
    state = state.copyWith(onboarded: true);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(
  FavoritesNotifier.new,
);

class FavoritesNotifier extends Notifier<Set<String>> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  @override
  Set<String> build() =>
      (_prefs.getStringList('smartdtm.favorites') ?? const []).toSet();
  Future<void> toggle(String id) async {
    final next = {...state};
    next.contains(id) ? next.remove(id) : next.add(id);
    state = next;
    await _prefs.setStringList('smartdtm.favorites', next.toList());
  }

  Future<void> clear() async {
    state = {};
    await _prefs.remove('smartdtm.favorites');
  }
}

final playbackProvider = NotifierProvider<PlaybackNotifier, Map<String, int>>(
  PlaybackNotifier.new,
);

class PlaybackNotifier extends Notifier<Map<String, int>> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  @override
  Map<String, int> build() {
    final result = <String, int>{};
    for (final key in _prefs.getKeys()) {
      if (key.startsWith('smartdtm.playback.') &&
          !key.endsWith('.duration') &&
          !key.endsWith('.completed') &&
          !key.endsWith('.updated')) {
        final value = _prefs.getInt(key);
        if (value != null) {
          result[key.substring('smartdtm.playback.'.length)] = value;
        }
      }
    }
    return result;
  }

  Future<void> save(String id, Duration value, {Duration? duration}) async {
    state = {...state, id: value.inSeconds};
    await _prefs.setInt('smartdtm.playback.$id', value.inSeconds);
    await _prefs.setString(
      'smartdtm.playback.$id.updated',
      DateTime.now().toUtc().toIso8601String(),
    );
    if (duration != null && duration > Duration.zero) {
      await _prefs.setInt('smartdtm.playback.$id.duration', duration.inSeconds);
      await _prefs.setBool(
        'smartdtm.playback.$id.completed',
        value.inMilliseconds / duration.inMilliseconds >= .9,
      );
    }
  }

  Future<void> clear() async {
    final keys = _prefs.getKeys().where(
      (key) => key.startsWith('smartdtm.playback.'),
    );
    for (final key in keys) {
      await _prefs.remove(key);
    }
    state = {};
  }
}
