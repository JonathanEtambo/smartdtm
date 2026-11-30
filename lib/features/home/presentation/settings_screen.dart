import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/storage/preferences.dart';
import '../../../l10n/app_localizations.dart';
import '../../bible/data/local_bible_store.dart';
import '../../replays/presentation/my_dtm_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.packageInfo, this.phoneLauncher, this.socialLauncher});
  final Future<PackageInfo>? packageInfo;
  final Future<bool> Function(Uri)? phoneLauncher;
  final Future<bool> Function(Uri)? socialLauncher;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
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
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  Widget _identityHeader() => Container(
    key: const Key('settings-brand-header'),
    width: double.infinity,
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF071321), Color(0xFF173B61)],
      ),
      borderRadius: BorderRadius.circular(26),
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

  Widget _about() => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.verified_outlined),
          title: const Text('SmartDTM'),
          subtitle: FutureBuilder<PackageInfo>(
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
        const Divider(height: 20),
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

  Future<void> _openSocial(String url) async {
    var opened = false;
    try {
      final uri = Uri.parse(url);
      opened = await (widget.socialLauncher?.call(uri) ??
          launchUrl(uri, mode: LaunchMode.externalApplication));
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_text(
          'Impossible d’ouvrir ce réseau social.',
          'Could not open this social network.',
          'Не удалось открыть социальную сеть.',
        )),
      ));
    }
  }

  Widget _socialMedia() {
    final links = [
      (name: 'WhatsApp', icon: Icons.forum_rounded, color: const Color(0xFF16835B),
        url: 'https://whatsapp.com/channel/0029Vb6yPB3DZ4LgSBgg7H1h'),
      (name: 'Facebook', icon: Icons.facebook_rounded, color: const Color(0xFF1877F2),
        url: 'https://www.facebook.com/share/1DCV2ex8HD/'),
      (name: 'Instagram', icon: Icons.camera_alt_rounded, color: const Color(0xFFC13584),
        url: 'https://www.instagram.com/eglisedtm?knvt=MTlnNWdwcGRzbXE2bg=='),
      (name: 'YouTube', icon: Icons.play_arrow_rounded, color: const Color(0xFFD9232E),
        url: 'https://youtube.com/@eglisedtm?si=zdBf4EF5Xg2b6QMX'),
      (name: 'TikTok', icon: Icons.music_note_rounded, color: const Color(0xFF172238),
        url: 'https://www.tiktok.com/@eglisedtm?_r=1&_t=ZS-9BqS64ofDjY'),
      (name: 'X', icon: Icons.close_rounded, color: const Color(0xFF172238),
        url: 'https://x.com/eglisedtm'),
    ];
    return _panel(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_text(
          'Retrouvez les actualités de l’Église DTM sur ses réseaux officiels.',
          'Follow Église DTM on its official social channels.',
          'Следите за новостями церкви DTM в официальных социальных сетях.',
        ), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 780 ? 6 :
              constraints.maxWidth >= 500 ? 3 : 2;
          final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
          return Wrap(
            spacing: 10, runSpacing: 10,
            children: [for (final link in links)
              SizedBox(
                width: width,
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: Key('settings-social-${link.name.toLowerCase()}'),
                    onTap: () => _openSocial(link.url),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: link.color,
                            child: Icon(link.icon, color: Colors.white, size: 22),
                          ),
                          const SizedBox(height: 7),
                          Text(link.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    ));
  }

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
        constraints: const BoxConstraints(maxWidth: 1120),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final preferences = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle(_text('Préférences', 'Preferences', 'Настройки')),
                _preferences(),
              ],
            );
            final local = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle(
                  _text('Données locales', 'Local data', 'Локальные данные'),
                ),
                _localData(),
              ],
            );
            return ListView(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? 28 : 16,
                vertical: wide ? 28 : 16,
              ),
              children: [
                _identityHeader(),
                const SizedBox(height: 16),
                _panel(
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.deepNavy,
                      child: Icon(
                        Icons.person_outline,
                        color: AppColors.premiumGold,
                      ),
                    ),
                    title: const Text(
                      'My DTM',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _text(
                        'Mon profil et mon espace personnel',
                        'My profile and personal space',
                        'Мой профиль и личное пространство',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MyDtmScreen(),
                      ),
                    ),
                  ),
                ),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: preferences),
                      const SizedBox(width: 18),
                      Expanded(child: local),
                    ],
                  )
                else ...[
                  preferences,
                  local,
                ],
                _sectionTitle(_text('Réseaux sociaux', 'Social networks', 'Социальные сети')),
                _socialMedia(),
                _sectionTitle(_text('À propos', 'About', 'О приложении')),
                _about(),
                _footer(),
              ],
            );
          },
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
