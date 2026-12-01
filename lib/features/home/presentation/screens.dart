import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../channels/presentation/channel_screens.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/storage/preferences.dart';
import '../../../core/config/environment.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/chbp_logo.dart';
import '../../../l10n/app_localizations.dart';
import '../../replays/data/mock_data.dart';
import '../../replays/domain/media_models.dart';
import '../../replays/presentation/replay_providers.dart';
import '../../replays/presentation/vod_playlists.dart';
import '../../replays/presentation/offline_preferred_player.dart';
import '../../replays/presentation/replay_video_actions.dart';
import '../../bible/presentation/notes_screen.dart';
import '../../bible/data/local_bible_store.dart';
import '../../video_player/common_video_player.dart';
import 'premium_broadcast_hero.dart';
import '../../youtube/presentation/youtube_catalog_screen.dart';
import '../../bible/presentation/bible_screen.dart';
import 'settings_screen.dart';

AppLocalizations l10n(BuildContext c) => AppLocalizations.of(c);
String lang(BuildContext c) => Localizations.localeOf(c).languageCode;
String clock(Duration d) =>
    '${d.inHours.toString().padLeft(2, '0')}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

final churchProgramsProvider = FutureProvider<List<Program>>((ref) async {
  final client = ApiClient(ApiConfig(baseUrl: '${VodConfig.siteUrl}/api/v1'));
  try {
    final response = await client.get('/programs', query: {'upcoming': '1'});
    final data = response.data;
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) => Program.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  } finally {
    client.close();
  }
});

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashState();
}

class _SplashState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  Timer? _timer;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_scheduled) {
      _scheduled = true;
      final reduced = MediaQuery.disableAnimationsOf(context);
      _timer = Timer(Duration(milliseconds: reduced ? 450 : 2100), _continue);
    }
  }

  void _continue() {
    if (!mounted) return;
    context.go(ref.read(settingsProvider).onboarded ? '/' : '/onboarding');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(color: AppColors.lightSurface),
        child: Center(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: _animation, curve: Curves.easeOut),
            child: ScaleTransition(
              scale: Tween(begin: .92, end: 1.0).animate(
                CurvedAnimation(parent: _animation, curve: Curves.easeOutBack),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ChbpLogo(
                    size: 0,
                    showPlatformName: true,
                    showConnectLabel: true,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n(context).tagline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.deepNavy),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends ConsumerState<OnboardingScreen> {
  int page = 0;
  final controller = PageController();
  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final pages = [
      (Icons.live_tv, t.onboardingLiveTitle, t.onboardingLiveBody),
      (Icons.replay, t.onboardingReplayTitle, t.onboardingReplayBody),
      (Icons.phone_android, t.onboardingMobileTitle, t.onboardingMobileBody),
    ];
    return Scaffold(
      appBar: AppBar(
        actions: [TextButton(onPressed: _finish, child: Text(t.skip))],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView(
              controller: controller,
              onPageChanged: (value) => setState(() => page = value),
              children: pages
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            item.$1,
                            size: 110,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 30),
                          Text(
                            item.$2,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            item.$3,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Expanded(child: LinearProgressIndicator(value: (page + 1) / 3)),
                const SizedBox(width: 20),
                FilledButton(
                  onPressed: page == 2
                      ? _finish
                      : () => controller.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                  child: Text(page == 2 ? t.start : t.next),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _finish() async {
    await ref.read(settingsProvider.notifier).finishOnboarding();
    if (mounted) context.go('/');
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  bool _bibleVisited = false;
  void _select(int value) => setState(() {
    index = value;
    if (value == 3) _bibleVisited = true;
  });
  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final pages = [
      YoutubeCatalogScreen(
        section: YoutubeSection.home,
        active: index == 0,
        onOpenVideos: () => _select(2),
        onOpenLive: () => _select(1),
      ),
      YoutubeCatalogScreen(section: YoutubeSection.live, active: index == 1),
      const ReplaysScreen(),
      _bibleVisited ? const BibleScreen() : const SizedBox.shrink(),
      const SettingsScreen(),
    ];
    final content = IndexedStack(
      index: index,
      children: List.generate(
        pages.length,
        (pageIndex) =>
            TickerMode(enabled: pageIndex == index, child: pages[pageIndex]),
      ),
    );
    final labels = [t.home, t.live, 'Vidéos', 'Bible', t.settings];
    final icons = [
      Icons.home_outlined,
      Icons.live_tv_outlined,
      Icons.video_library_outlined,
      Icons.menu_book_outlined,
      Icons.settings_outlined,
    ];
    final selectedIcons = [
      Icons.home_rounded,
      Icons.live_tv_rounded,
      Icons.video_library_rounded,
      Icons.menu_book_rounded,
      Icons.settings_rounded,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final expandedRail = constraints.maxWidth >= 1280;
        return Scaffold(
          body: wide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: index,
                      onDestinationSelected: _select,
                      extended: expandedRail,
                      minWidth: 82,
                      minExtendedWidth: 224,
                      backgroundColor: AppColors.deepNavy,
                      indicatorColor: AppColors.premiumGold,
                      selectedIconTheme: const IconThemeData(
                        color: AppColors.deepNavy,
                      ),
                      unselectedIconTheme: const IconThemeData(
                        color: Color(0xFFC9D6E5),
                      ),
                      selectedLabelTextStyle: const TextStyle(
                        color: AppColors.premiumGold,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                      unselectedLabelTextStyle: const TextStyle(
                        color: Color(0xFFC9D6E5),
                        fontSize: 13,
                      ),
                      labelType: expandedRail
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      leading: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 26, 16, 32),
                        child: expandedRail
                            ? const Row(
                                children: [
                                  ChbpLogo(size: 48),
                                  SizedBox(width: 12),
                                  Text(
                                    'SmartDTM',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              )
                            : const ChbpLogo(size: 48),
                      ),
                      destinations: List.generate(
                        labels.length,
                        (i) => NavigationRailDestination(
                          icon: Icon(icons[i]),
                          selectedIcon: Icon(selectedIcons[i]),
                          label: Text(labels[i]),
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: content),
                  ],
                )
              : content,
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  key: const Key('main-icon-navigation'),
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  selectedIndex: index,
                  onDestinationSelected: _select,
                  destinations: List.generate(
                    labels.length,
                    (i) => NavigationDestination(
                      tooltip: labels[i],
                      icon: Icon(icons[i]),
                      selectedIcon: Icon(selectedIcons[i]),
                      label: labels[i],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n(context), language = lang(context);
    final progress = ref.watch(playbackProvider);
    final churchPrograms =
        ref.watch(churchProgramsProvider).asData?.value ?? const <Program>[];
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          floating: true,
          title: const BrandTitle(),
          actions: [
            IconButton(
              onPressed: () => context.push('/channels/search'),
              icon: const Icon(Icons.search),
            ),
            IconButton(
              onPressed: () {},
              icon: const Icon(Icons.favorite_border),
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (churchPrograms.isNotEmpty)
                PremiumBroadcastHero(
                  program: churchPrograms.first,
                  language: language,
                  onWatchLive: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const LiveScreen())),
                  onPrograms: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProgramsScreen()),
                  ),
                ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () => context.push('/channels/search'),
                borderRadius: BorderRadius.circular(16),
                child: InputDecorator(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: t.searchChannels,
                  ),
                  child: const SizedBox(height: 24),
                ),
              ),
              const SizedBox(height: 16),
              const HomeChannelSections(),
              if (progress.isNotEmpty) ...[
                SectionTitle(t.continueWatching),
                ReplayStrip(
                  items: replays
                      .where((r) => progress.containsKey(r.id))
                      .toList(),
                ),
              ],
              SectionTitle(t.recentReplays),
              ReplayStrip(items: replays.take(6).toList()),
              SectionTitle(t.popularShows),
              ReplayStrip(items: replays.where((r) => r.isPopular).toList()),
              SectionTitle(t.upcoming),
              ...churchPrograms
                  .where((p) => p.isUpcoming)
                  .take(3)
                  .map((p) => ProgramTile(program: p, language: language)),
            ]),
          ),
        ),
      ],
    );
  }
}

class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key});
  @override
  Widget build(BuildContext context) =>
      const ChbpLogo(size: 42, showPlatformName: true, showConnectLabel: true);
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
    ),
  );
}

class LiveHero extends StatelessWidget {
  const LiveHero({super.key, required this.program});
  final Program program;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Chip(
            avatar: const Icon(
              Icons.circle,
              size: 11,
              color: AppColors.liveRed,
            ),
            label: Text(l10n(context).live),
          ),
          Text(
            program.title.resolve(lang(context)),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const LiveScreen())),
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n(context).watchLive),
          ),
        ],
      ),
    ),
  );
}

class LiveScreen extends ConsumerWidget {
  const LiveScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n(context);
    final channelState = ref.watch(channelsProvider);
    return Scaffold(
      backgroundColor: AppColors.deepNavy,
      appBar: AppBar(title: Text(t.live, maxLines: 1)),
      body: channelState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(t.serverUnavailable)),
        data: (feed) {
          if (feed.channels.isEmpty) return Center(child: Text(t.noChannels));
          final channel = feed.channels.first;
          final current = channel.currentProgram;
          final next = channel.nextProgram;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.lg),
                child: channel.isLive
                    ? CommonVideoPlayer(
                        url: channel.streamUrl,
                        purpose: MediaPurpose.live,
                      )
                    : AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Center(child: Text(t.channelOffline)),
                      ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                current?.title.resolve(lang(context)) ?? channel.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (next != null) ...[
                const SizedBox(height: AppSpacing.xl),
                Text(
                  t.nextProgram,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: ListTile(
                    title: Text(next.title.resolve(lang(context))),
                    trailing: Text(
                      DateFormat.Hm(lang(context)).format(next.start),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class ProgramsScreen extends ConsumerWidget {
  const ProgramsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = lang(context), t = l10n(context);
    final feed = ref.watch(churchProgramsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.programs)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(label: Text(t.today), selected: true),
              ChoiceChip(label: Text(t.tomorrow), selected: false),
              ChoiceChip(label: Text(t.thisWeek), selected: false),
            ],
          ),
          ...feed.when(
            data: (items) => items.isEmpty
                ? [
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Aucun programme publié à venir.'),
                    ),
                  ]
                : items
                      .map((p) => ProgramTile(program: p, language: language))
                      .toList(),
            loading: () => [const Center(child: CircularProgressIndicator())],
            error: (_, _) => [
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Programmes indisponibles. Réessayez plus tard.'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ProgramTile extends StatelessWidget {
  const ProgramTile({super.key, required this.program, required this.language});
  final Program program;
  final String language;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      isThreeLine: true,
      leading: CircleAvatar(
        child: Text(DateFormat.Hm(language).format(program.start)),
      ),
      title: Text(
        program.title.resolve(language),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${program.category.resolve(language)} · ${program.presenter}\n${program.isLive
            ? l10n(context).live
            : program.isUpcoming
            ? l10n(context).upcoming
            : l10n(context).completed}',
      ),
      trailing: program.replayId == null ? null : const Icon(Icons.replay),
    ),
  );
}

class ReplaysScreen extends ConsumerStatefulWidget {
  const ReplaysScreen({super.key});
  @override
  ConsumerState<ReplaysScreen> createState() => _ReplaysState();
}

class _ReplaysState extends ConsumerState<ReplaysScreen> {
  String query = '';
  String filter = 'all';

  @override
  void initState() {
    super.initState();
    ref.invalidate(replayCatalogueProvider);
    ref.invalidate(vodPlaylistsProvider);
  }

  Future<void> _refresh() async {
    ref.invalidate(vodPlaylistsProvider);
    await ref.refresh(replayCatalogueProvider.future).then((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context), catalogue = ref.watch(replayCatalogueProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.replays),
        actions: [
          IconButton(
            tooltip: 'Mes téléchargements',
            onPressed: () => context.push('/downloads'),
            icon: const Icon(Icons.download_done_outlined),
          ),
        ],
      ),
      body: catalogue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                VodConfig.apiBaseUrl.isEmpty
                    ? 'API vidéo SmartDTM non configurée.'
                    : 'Service vidéo indisponible. Vérifiez la connexion.',
              ),
              FilledButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: Text(t.retry),
              ),
            ],
          ),
        ),
        data: (loaded) {
          var items = loaded.where((replay) {
            final value = query.trim().toLowerCase();
            return value.isEmpty ||
                replay.title.allValues.any(
                  (title) => title.toLowerCase().contains(value),
                ) ||
                replay.presenter.toLowerCase().contains(value);
          }).toList();
          if (filter == 'popular') {
            items = items.where((e) => e.isPopular).toList();
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = (constraints.maxWidth - 1320) / 2;
                final inset = side > 24 ? side : 24.0;
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(inset, 24, inset, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Vidéos de votre église',
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Retrouvez les rediffusions et playlists publiées.',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 22),
                            const VodPlaylistStrip(),
                            TextField(
                              onChanged: (v) => setState(() => query = v),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search),
                                hintText: t.searchHint,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children:
                                    [
                                          ('all', t.all),
                                          ('recent', t.recent),
                                          ('popular', t.popular),
                                        ]
                                        .map(
                                          (e) => Padding(
                                            padding: const EdgeInsets.only(
                                              right: 8,
                                            ),
                                            child: ChoiceChip(
                                              label: Text(e.$2),
                                              selected: filter == e.$1,
                                              onSelected: (_) =>
                                                  setState(() => filter = e.$1),
                                            ),
                                          ),
                                        )
                                        .toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    items.isEmpty
                        ? SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(child: Text(t.noReplay)),
                          )
                        : SliverPadding(
                            padding: EdgeInsets.fromLTRB(inset, 0, inset, 24),
                            sliver: SliverGrid(
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 360,
                                    mainAxisExtent: 315,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                  ),
                              delegate: SliverChildBuilderDelegate(
                                (c, i) => ReplayCard(replay: items[i]),
                                childCount: items.length,
                              ),
                            ),
                          ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class ReplayStrip extends StatelessWidget {
  const ReplayStrip({super.key, required this.items});
  final List<Replay> items;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 315,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (_, i) =>
          SizedBox(width: 260, child: ReplayCard(replay: items[i])),
    ),
  );
}

class ReplayCard extends ConsumerWidget {
  const ReplayCard({super.key, required this.replay});
  final Replay replay;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final position = ref.watch(playbackProvider)[replay.id] ?? 0;
    return Card(
      color: const Color(0xFF10243E),
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      child: InkWell(
        hoverColor: const Color(0xFF214267),
        onTap: () => context.push('/replay/${replay.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: const Color(0xFF071321),
                    child: replay.thumbnailUrl.isEmpty
                        ? const Icon(
                            Icons.ondemand_video,
                            size: 54,
                            color: Colors.white70,
                          )
                        : Image.network(
                            replay.thumbnailUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.ondemand_video,
                              size: 54,
                              color: Colors.white70,
                            ),
                          ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0x99071321)],
                      ),
                    ),
                  ),
                  const Center(
                    child: Icon(
                      Icons.play_circle_fill_rounded,
                      size: 54,
                      color: Color(0xFFD4AA68),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xCC071321),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        child: Text(
                          clock(replay.duration),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (position > 0 && replay.duration.inSeconds > 0)
              LinearProgressIndicator(
                value: (position / replay.duration.inSeconds).clamp(0, 1),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            replay.title.resolve(lang(context)),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            replay.broadcastDate.year > 1970
                                ? DateFormat.yMd(
                                    lang(context),
                                  ).format(replay.broadcastDate)
                                : 'Date non disponible',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Color(0xFFA9BDD5)),
                          ),
                        ],
                      ),
                    ),
                    ReplayVideoActions(
                      replay: replay,
                      compact: true,
                      onPlay: () => context.push('/watch/${replay.id}'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ReplayDetailScreen extends ConsumerWidget {
  const ReplayDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(replayDetailsProvider(id));
    final t = l10n(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.deepNavy,
        foregroundColor: Colors.white,
        title: Text(t.showDetails,
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton.icon(
            onPressed: () => ref.invalidate(replayDetailsProvider(id)),
            icon: const Icon(Icons.refresh),
            label: Text(t.retry),
          ),
        ),
        data: (replay) => _ReplayDetails(replay: replay),
      ),
    );
  }
}

class _ReplayDetails extends ConsumerWidget {
  const _ReplayDetails({required this.replay});
  final Replay replay;

  Widget _detailLine(BuildContext context, IconData icon, String label, String value) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: AppColors.matteGold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                    letterSpacing: 1, color: colors.onSurfaceVariant)),
                const SizedBox(height: 3),
                Text(value, style: TextStyle(color: colors.onSurface,
                    fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = replay.id;
    final t = l10n(context);
    final language = lang(context);
    final position = ref.watch(playbackProvider)[id] ?? 0;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = replay.title.resolve(language);
    final category = replay.categoryName.resolve(language).trim();
    final shortDescription = replay.shortDescription.resolve(language).trim();
    final fullDescription = replay.fullDescription.resolve(language).trim();
    final description = fullDescription.isNotEmpty ? fullDescription : shortDescription;
    final imageUrl = replay.bannerUrl.isNotEmpty ? replay.bannerUrl : replay.thumbnailUrl;
    final date = replay.broadcastDate.year > 1970
        ? DateFormat.yMMMMd(language).format(replay.broadcastDate)
        : 'Date non disponible';
    final dark = theme.brightness == Brightness.dark;
    final panelColor = dark ? AppColors.darkSurface : Colors.white;
    final borderColor = dark ? Colors.white12 : AppColors.deepNavy.withValues(alpha: .09);

    return LayoutBuilder(
      builder: (context, limits) {
        final narrow = limits.maxWidth < 760;
        final inset = limits.maxWidth < 480 ? 16.0 : 28.0;
        final info = Container(
          padding: EdgeInsets.all(narrow ? 20 : 28),
          decoration: BoxDecoration(
            color: panelColor,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('À PROPOS DE CETTE ÉMISSION',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                      letterSpacing: 1.4, color: AppColors.matteGold)),
              const SizedBox(height: 14),
              if (description.isNotEmpty)
                Text(description, style: theme.textTheme.bodyLarge?.copyWith(
                    height: 1.6, color: colors.onSurface)),
              if (description.isEmpty)
                Text('Retrouvez cette vidéo de votre église dans SmartDTM.',
                    style: TextStyle(color: colors.onSurfaceVariant)),
              const SizedBox(height: 20),
              Divider(color: borderColor),
              if (category.isNotEmpty)
                _detailLine(context, Icons.category_outlined, 'CATÉGORIE', category),
              _detailLine(context, Icons.calendar_today_outlined, 'DATE', date),
              if (replay.duration > Duration.zero)
                _detailLine(context, Icons.schedule_outlined, 'DURÉE', clock(replay.duration)),
              if (replay.presenter.trim().isNotEmpty)
                _detailLine(context, Icons.person_outline, 'PRÉSENTATION', replay.presenter),
            ],
          ),
        );
        final actions = Container(
          padding: EdgeInsets.all(narrow ? 20 : 28),
          decoration: BoxDecoration(
            color: panelColor,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('VOTRE VIDÉO', style: TextStyle(fontSize: 11,
                  fontWeight: FontWeight.w800, letterSpacing: 1.4,
                  color: AppColors.matteGold)),
              const SizedBox(height: 8),
              Text('Regardez, partagez ou retrouvez cette émission plus tard.',
                  style: TextStyle(color: colors.onSurfaceVariant)),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => context.push('/watch/$id'),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(position > 0
                      ? t.resumeAt(clock(Duration(seconds: position))) : t.play),
                ),
              ),
              const SizedBox(height: 14),
              ReplayVideoActions(replay: replay),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => context.push('/downloads'),
                icon: const Icon(Icons.download_done_outlined),
                label: const Text('Mes téléchargements'),
              ),
            ],
          ),
        );

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(inset, 12, inset, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: AspectRatio(
                      aspectRatio: narrow ? 16 / 10 : 21 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: AppColors.deepNavy),
                          if (imageUrl.isEmpty)
                            const Center(child: Opacity(
                              opacity: .28,
                              child: ChbpLogo(size: 164),
                            )),
                          if (imageUrl.isNotEmpty)
                            Image.network(imageUrl, fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => const Center(
                                  child: Opacity(opacity: .28,
                                      child: ChbpLogo(size: 164)))),
                          const DecoratedBox(decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Color(0xAA071321)],
                              stops: [.48, 1],
                            ),
                          )),
                          Positioned(
                            top: 18, left: 18,
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: const Color(0xD9071321),
                                  borderRadius: BorderRadius.circular(40)),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                child: Text('REDIFFUSION SMARTDTM',
                                    style: TextStyle(color: AppColors.premiumGold,
                                        fontSize: 11, fontWeight: FontWeight.w800,
                                        letterSpacing: 1.2)),
                              ),
                            ),
                          ),
                          Center(
                            child: Material(
                              color: AppColors.premiumGold,
                              shape: const CircleBorder(),
                              elevation: 8,
                              child: IconButton(
                                tooltip: 'Lire la vidéo',
                                onPressed: () => context.push('/watch/$id'),
                                icon: const Icon(Icons.play_arrow_rounded,
                                    color: AppColors.deepNavy, size: 34),
                                iconSize: 38,
                                padding: const EdgeInsets.all(18),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text('VIDÉOTHÈQUE · ÉGLISE DTM',
                      style: const TextStyle(color: AppColors.matteGold,
                          fontSize: 11, fontWeight: FontWeight.w800,
                          letterSpacing: 1.4)),
                  const SizedBox(height: 8),
                  Text(title, style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800, color: colors.onSurface)),
                  const SizedBox(height: 10),
                  Text([if (category.isNotEmpty) category, date,
                    if (replay.duration > Duration.zero) clock(replay.duration)].join('  ·  '),
                    style: TextStyle(color: colors.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  if (narrow) ...[
                    actions,
                    const SizedBox(height: 14),
                    info,
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: info),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: actions),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ReplayPlayerScreen extends ConsumerStatefulWidget {
  const ReplayPlayerScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ReplayPlayerScreen> createState() => _ReplayPlayerState();
}

class _ReplayPlayerState extends ConsumerState<ReplayPlayerScreen> {
  bool started = false;
  int companion = 0;
  bool companionOpen = false;
  List<BibleVerse> pendingVerses = const [];
  int pendingVerseGeneration = 0;
  @override
  void didUpdateWidget(covariant ReplayPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) started = false;
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final state = ref.watch(replayDetailsProvider(id));
    return Scaffold(
      appBar: AppBar(title: Text(l10n(context).replays)),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n(context).videoUnavailable)),
        data: (replay) => LayoutBuilder(
          builder: (context, limits) {
            final wide = limits.maxWidth >= 900;
            final videoContent = ListView(
              children: [
                OfflinePreferredPlayer(
                  key: ValueKey(replay.id),
                  replay: replay,
                  onStarted: () => setState(() => started = true),
                  onProgress: (p) => ref
                      .read(playbackProvider.notifier)
                      .save(id, p, duration: replay.duration),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        replay.title.resolve(lang(context)),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 6),
                      Text('${replay.viewCount} ${replay.viewCount == 1 ? 'vue' : 'vues'} sur SmartDTM',
                        style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 12),
                      Text(replay.shortDescription.resolve(lang(context))),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [ReplayVideoActions(replay: replay)],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => setState(() {
                              companion = 0;
                              companionOpen = true;
                            }),
                            icon: const Icon(Icons.menu_book_outlined),
                            label: const Text('Bible'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => setState(() {
                              companion = 1;
                              companionOpen = true;
                            }),
                            icon: const Icon(Icons.edit_note),
                            label: const Text('Notes'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
            final panel = Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () => setState(() => companion = 0),
                        icon: const Icon(Icons.menu_book_outlined),
                        label: const Text('Bible'),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () => setState(() => companion = 1),
                        icon: const Icon(Icons.edit_note),
                        label: const Text('Notes'),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fermer le panneau',
                      onPressed: () => setState(() => companionOpen = false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Expanded(
                  child: IndexedStack(
                    index: companion,
                    children: [
                      BibleScreen(
                        embedded: true,
                        onOpenNotes: () => setState(() => companion = 1),
                        onAddToNote: (verses) => setState(() {
                          pendingVerses = verses;
                          pendingVerseGeneration++;
                          companion = 1;
                        }),
                      ),
                      NotesScreen(
                        key: ValueKey(pendingVerseGeneration),
                        embedded: true,
                        videoId: 'smartdtm-hosted:$id',
                        verses: pendingVerses,
                      ),
                    ],
                  ),
                ),
              ],
            );
            if (wide) {
              return Row(
                children: [
                  Expanded(child: videoContent),
                  if (companionOpen) ...[
                    SizedBox(
                      width: (limits.maxWidth * .42).clamp(360, 600).toDouble(),
                      child: panel,
                    ),
                  ],
                ],
              );
            }
            return Column(
              children: [
                Expanded(flex: companionOpen ? 5 : 1, child: videoContent),
                if (companionOpen) Expanded(flex: 5, child: panel),
              ],
            );
          },
        ),
      ),
    );
  }
}
