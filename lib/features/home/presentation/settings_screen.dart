import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:http/http.dart' as http;

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/config/environment.dart';
import '../../../core/storage/preferences.dart';
import '../../../l10n/app_localizations.dart';
import '../../bible/data/local_bible_store.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.packageInfo, this.phoneLauncher});
  final Future<PackageInfo>? packageInfo;
  final Future<bool> Function(Uri)? phoneLauncher;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Map<String, String> _serviceState = const {};
  bool _checkingServices = false;
  late final Future<PackageInfo> _packageInfo =
      widget.packageInfo ?? PackageInfo.fromPlatform();

  String _text(String fr, String en, String ru) =>
      switch (Localizations.localeOf(context).languageCode) {
        'en' => en,
        'ru' => ru,
        _ => fr,
      };

  Future<void> _confirmClear({required bool history}) async {
    final title = history
        ? _text(
            'Effacer l’historique de lecture ?',
            'Clear watch history?',
            'Очистить историю просмотра?',
          )
        : _text(
            'Effacer les favoris vidéo ?',
            'Clear video favorites?',
            'Очистить избранные видео?',
          );
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_text('Annuler', 'Cancel', 'Отмена')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_text('Effacer', 'Clear', 'Очистить')),
          ),
        ],
      ),
    );
    if (approved != true) return;
    if (history) {
      await ref.read(playbackProvider.notifier).clear();
    } else {
      await ref.read(favoritesProvider.notifier).clear();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text('Données effacées', 'Data cleared', 'Данные удалены'),
          ),
        ),
      );
    }
  }

  Future<void> _showBibleLicenses() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _text('Licences des Bibles', 'Bible licenses', 'Лицензии Библий'),
        ),
        content: SizedBox(
          width: 620,
          height: 440,
          child: FutureBuilder<LocalBibleStore>(
            future: LocalBibleStore.open(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  _text(
                    'Notices indisponibles',
                    'Notices unavailable',
                    'Лицензии недоступны',
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final store = snapshot.data!;
              return ListView(
                children: [
                  for (final translation in store.translations())
                    ExpansionTile(
                      title: Text(translation['name']!),
                      subtitle: Text(translation['license']!),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: SelectableText(
                            store.notice(translation['code']!),
                          ),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_text('Fermer', 'Close', 'Закрыть')),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );

  Widget _panel(Widget child) => Card(
    margin: EdgeInsets.zero,
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  Widget _identityHeader() => Container(
    key: const Key('settings-brand-header'),
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: AppColors.deepNavy,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.premiumGold.withValues(alpha: .4)),
    ),
    child: Row(
      children: [
        Image.asset(
          AppAssets.appIcon,
          width: 76,
          height: 76,
          fit: BoxFit.contain,
          semanticLabel: 'Logo SmartDTM',
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SmartDTM',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _text(
                  'Votre espace de foi, partout avec vous.',
                  'Your space of faith, wherever you are.',
                  'Ваша вера всегда с вами.',
                ),
                style: const TextStyle(color: AppColors.premiumGold),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _preferences() {
    final settings = ref.watch(settingsProvider);
    final t = AppLocalizations.of(context);
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.language),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t.language,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (code, label) in [
                ('fr', 'Français'),
                ('en', 'English'),
                ('ru', 'Русский'),
              ])
                ChoiceChip(
                  key: Key('settings-language-$code'),
                  label: Text(label),
                  selected: settings.locale.languageCode == code,
                  onSelected: (_) =>
                      ref.read(settingsProvider.notifier).setLocale(code),
                ),
            ],
          ),
          const Divider(height: 32),
          Row(
            children: [
              const Icon(Icons.palette_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t.theme,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (mode, label) in [
                (ThemeMode.light, t.light),
                (ThemeMode.dark, t.dark),
                (ThemeMode.system, t.system),
              ])
                ChoiceChip(
                  key: Key('settings-theme-${mode.name}'),
                  label: Text(label),
                  selected: settings.themeMode == mode,
                  onSelected: (_) =>
                      ref.read(settingsProvider.notifier).setTheme(mode),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _localData() => _panel(
    Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.history),
          title: Text(
            _text(
              'Effacer l’historique de lecture',
              'Clear watch history',
              'Очистить историю просмотра',
            ),
          ),
          onTap: () => _confirmClear(history: true),
        ),
        const Divider(height: 1),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.heart_broken_outlined),
          title: Text(
            _text(
              'Effacer les favoris vidéo',
              'Clear video favorites',
              'Очистить избранные видео',
            ),
          ),
          onTap: () => _confirmClear(history: false),
        ),
      ],
    ),
  );

  Widget _support() {
    return _panel(
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.support_agent, size: 32),
        title: Text(_text('Assistance', 'Support', 'Поддержка')),
        subtitle: Text(
          _text(
            'Les coordonnées officielles SmartDTM seront affichées dès leur validation.',
            'Official SmartDTM contact details will appear after validation.',
            'Официальные контакты SmartDTM появятся после подтверждения.',
          ),
        ),
      ),
    );
  }

  Future<void> _checkServices() async {
    if (_checkingServices) return;
    setState(() => _checkingServices = true);
    final api = ApiConfig.forEnvironment(activeEnvironment).baseUrl;
    const youtubeOverride = String.fromEnvironment(
      'SMARTDTM_YOUTUBE_API_BASE_URL',
    );
    final youtube = youtubeOverride.isNotEmpty
        ? youtubeOverride
        : api.replaceFirst(RegExp(r'/api/v1/?$'), '/api/youtube');
    final endpoints = <String, String>{
      'API': api,
      'VOD': VodConfig.apiBaseUrl,
      'YouTube': youtube,
    };
    final states = <String, String>{};
    final client = http.Client();
    try {
      for (final entry in endpoints.entries) {
        final uri = Uri.tryParse(entry.value);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
          states[entry.key] = 'Non configurée';
          continue;
        }
        final path = entry.key == 'YouTube'
            ? '/live'
            : (entry.key == 'VOD' ? '/replays?per_page=1' : '/health');
        try {
          final response = await client
              .get(Uri.parse('${entry.value}$path'))
              .timeout(const Duration(seconds: 8));
          states[entry.key] = response.statusCode == 200
              ? 'HTTP 200'
              : 'HTTP ${response.statusCode}';
        } catch (_) {
          states[entry.key] = 'Connexion impossible';
        }
      }
    } finally {
      client.close();
      if (mounted) {
        setState(() {
          _serviceState = states;
          _checkingServices = false;
        });
      }
    }
  }

  Widget _apiDiagnostics() {
    final api = ApiConfig.forEnvironment(activeEnvironment).baseUrl;
    const youtubeOverride = String.fromEnvironment(
      'SMARTDTM_YOUTUBE_API_BASE_URL',
    );
    const playerOrigin = String.fromEnvironment('SMARTDTM_PLAYER_ORIGIN');
    final youtube = youtubeOverride.isNotEmpty
        ? youtubeOverride
        : api.replaceFirst(RegExp(r'/api/v1/?$'), '/api/youtube');
    final endpoints = <String, String>{
      'API': api,
      'VOD': VodConfig.apiBaseUrl,
      'YouTube': youtube,
      'Lecteur': playerOrigin,
    };
    String label(String value) {
      final uri = Uri.tryParse(value);
      return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
          ? '${uri.origin}${uri.path}'
          : 'Non configurée';
    }

    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Connexion SmartDTM'),
          for (final entry in endpoints.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(entry.key),
              subtitle: Text(label(entry.value)),
              trailing: entry.key == 'Lecteur'
                  ? null
                  : Text(_serviceState[entry.key] ?? 'Non testée'),
            ),
          OutlinedButton.icon(
            onPressed: _checkingServices ? null : _checkServices,
            icon: const Icon(Icons.wifi_tethering),
            label: const Text('Tester les services'),
          ),
        ],
      ),
    );
  }

  Widget _about() => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Image.asset(
              AppAssets.logo,
              width: 210,
              height: 70,
              fit: BoxFit.contain,
              semanticLabel: 'Logo SmartDTM',
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'SmartDTM',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: FutureBuilder<PackageInfo>(
            future: _packageInfo,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return Text(
                  _text(
                    'Version indisponible',
                    'Version unavailable',
                    'Версия недоступна',
                  ),
                );
              }
              final info = snapshot.data!;
              return Text(
                '${AppLocalizations.of(context).version} '
                '${info.version}${info.buildNumber.isEmpty ? '' : ' (${info.buildNumber})'}',
                key: const Key('settings-version'),
              );
            },
          ),
        ),
        const Divider(height: 28),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.menu_book_outlined),
          title: Text(
            _text('Licences des Bibles', 'Bible licenses', 'Лицензии Библий'),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _showBibleLicenses,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.info_outline),
          title: Text(
            _text(
              'Licences des composants',
              'Component licenses',
              'Лицензии компонентов',
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'SmartDTM',
            applicationIcon: Padding(
              padding: const EdgeInsets.all(8),
              child: Image.asset(AppAssets.appIcon, width: 48, height: 48),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _footer() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 30, 16, 18),
    child: Column(
      children: [
        Divider(color: Theme.of(context).colorScheme.outlineVariant),
        const SizedBox(height: 12),
        Text(
          'Powered by FraiseTech',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 840),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          children: [
            _identityHeader(),
            _panel(
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: Text(
                  _text(
                    'Rejoindre un département',
                    'Join a department',
                    'Присоединиться к отделу',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DepartmentScreen(),
                  ),
                ),
              ),
            ),
            _sectionTitle(_text('Préférences', 'Preferences', 'Настройки')),
            _preferences(),
            _sectionTitle(_text('Connexion', 'Connection', 'Подключение')),
            _apiDiagnostics(),
            _sectionTitle(
              _text('Données locales', 'Local data', 'Локальные данные'),
            ),
            _localData(),
            _sectionTitle(_text('Assistance', 'Support', 'Поддержка')),
            _support(),
            _sectionTitle(_text('À propos', 'About', 'О приложении')),
            _about(),
            _footer(),
          ],
        ),
      ),
    ),
  );
}

class DepartmentScreen extends StatelessWidget {
  const DepartmentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    final title = switch (language) {
      'en' => 'Join a department',
      'ru' => 'Присоединиться к отделу',
      _ => 'Rejoindre un département',
    };
    final message = switch (language) {
      'en' => 'Feature coming soon',
      'ru' => 'Функция скоро появится',
      _ => 'Fonctionnalité prochainement disponible',
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
