import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../channels/presentation/channel_screens.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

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
import '../../replays/presentation/hosted_video_player.dart';
import '../../bible/presentation/notes_screen.dart';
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
      YoutubeCatalogScreen(section: YoutubeSection.home, active: index == 0),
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
        return Scaffold(
          body: wide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: index,
                      onDestinationSelected: _select,
                      labelType: NavigationRailLabelType.all,
                      leading: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: ChbpLogo(size: 54),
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
      appBar: AppBar(title: Text(t.replays)),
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
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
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
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 360,
                                mainAxisExtent: 285,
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
    height: 285,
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
      child: InkWell(
        onTap: () => context.push('/replay/${replay.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: replay.thumbnailUrl.isEmpty
                    ? Center(
                        child: Icon(
                          Icons.play_circle,
                          size: 60,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      )
                    : Image.network(
                        replay.thumbnailUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Icon(Icons.play_circle, size: 60),
                        ),
                      ),
              ),
            ),
            if (position > 0 && replay.duration.inSeconds > 0)
              LinearProgressIndicator(
                value: (position / replay.duration.inSeconds).clamp(0, 1),
              ),
            Padding(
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
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${replay.categoryName.resolve(lang(context))} · ${clock(replay.duration)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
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
      appBar: AppBar(title: Text(t.showDetails)),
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
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = replay.id;
    final t = l10n(context);
    final language = lang(context);
    final position = ref.watch(playbackProvider)[id] ?? 0;
    return ListView(
      children: [
        Container(
          height: 230,
          color: Theme.of(context).colorScheme.primaryContainer,
          child: replay.thumbnailUrl.isEmpty
              ? const Icon(Icons.ondemand_video, size: 100)
              : Image.network(
                  replay.thumbnailUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.ondemand_video, size: 100),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                replay.title.resolve(language),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                '${replay.categoryName.resolve(language)} · ${DateFormat.yMMMMd(language).format(replay.broadcastDate)} · ${clock(replay.duration)}',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: () => context.push('/watch/$id'),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(
                      position > 0
                          ? t.resumeAt(clock(Duration(seconds: position)))
                          : t.play,
                    ),
                  ),
                  if (replay.downloadAllowed)
                    OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Téléchargement après connexion'),
                    ),
                  OutlinedButton.icon(
                    onPressed: null,
                    icon: Icon(Icons.favorite_border),
                    label: Text('Favori'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(text: replay.videoUrl),
                    ),
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Partager'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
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
        data: (replay) => ListView(
          children: [
            HostedVideoPlayer(
              key: ValueKey(replay.id),
              url: replay.videoUrl,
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
                  const SizedBox(height: 12),
                  if (started) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const BibleScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.menu_book_outlined),
                          label: const Text('Bible'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  NotesScreen(videoId: 'smartdtm-hosted:$id'),
                            ),
                          ),
                          icon: const Icon(Icons.edit_note),
                          label: const Text('Notes'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
