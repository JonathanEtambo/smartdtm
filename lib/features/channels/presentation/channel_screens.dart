import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/environment.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/preferences.dart';
import '../../../l10n/app_localizations.dart';
import '../../replays/domain/media_models.dart';
import '../../video_player/common_video_player.dart';
import '../../realtime/data/websocket_service.dart';
import '../../realtime/domain/realtime_models.dart';
import '../../realtime/presentation/realtime_controller.dart';
import '../data/channel_repository.dart';
import '../domain/channel.dart';
import '../domain/channel_query.dart';

final channelRepositoryProvider = Provider<ChannelRepository>((ref) {
  final client = ApiClient(ApiConfig.forEnvironment(activeEnvironment));
  final repository = ChannelRepository(
    ref.watch(sharedPreferencesProvider),
    client: client,
  );
  ref.onDispose(repository.close);
  return repository;
});
final channelsProvider = FutureProvider<ChannelFeed>(
  (ref) => ref.watch(channelRepositoryProvider).fetchFeed(),
);
final channelDetailsProvider = FutureProvider.autoDispose
    .family<Channel, String>(
      (ref, slug) => ref.watch(channelRepositoryProvider).fetchDetail(slug),
    );

class ChannelListScreen extends ConsumerWidget {
  const ChannelListScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final state = ref.watch(channelsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.liveChannels),
        actions: [
          IconButton(
            onPressed: () => context.push('/channels/search'),
            icon: const Icon(Icons.search),
            tooltip: t.searchHint,
          ),
          IconButton(
            onPressed: () => _refreshChannels(ref),
            icon: const Icon(Icons.refresh),
            tooltip: t.refresh,
          ),
        ],
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _Message(
          text: t.serverUnavailable,
          retryLabel: t.retry,
          retry: () => _refreshChannels(ref),
        ),
        data: (feed) => RefreshIndicator(
          onRefresh: () => _refreshChannels(ref),
          child: feed.channels.isEmpty
              ? ListView(
                  children: [
                    const SizedBox(height: 180),
                    _Message(text: t.noChannels),
                  ],
                )
              : _ChannelCatalog(feed: feed),
        ),
      ),
    );
  }
}

class SearchChannelsScreen extends ConsumerStatefulWidget {
  const SearchChannelsScreen({super.key});
  @override
  ConsumerState<SearchChannelsScreen> createState() =>
      _SearchChannelsScreenState();
}

class _SearchChannelsScreenState extends ConsumerState<SearchChannelsScreen> {
  final controller = TextEditingController();
  Timer? debounce;
  String text = '';
  ChannelRegion region = ChannelRegion.all;
  String? category;
  @override
  void dispose() {
    debounce?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final state = ref.watch(channelsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.searchChannels)),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _Message(text: t.serverUnavailable),
        data: (feed) {
          final categories =
              feed.channels
                  .map((c) => c.categoryName ?? c.category)
                  .whereType<String>()
                  .where((v) => v.isNotEmpty)
                  .toSet()
                  .toList()
                ..sort();
          final results = ChannelQuery(
            text: text,
            region: region,
            category: category,
          ).apply(feed.channels);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: t.searchChannels,
                  ),
                  onChanged: (value) {
                    debounce?.cancel();
                    debounce = Timer(const Duration(milliseconds: 250), () {
                      if (mounted) setState(() => text = value);
                    });
                  },
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final item in ChannelRegion.values)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FilterChip(
                          label: Text(
                            item == ChannelRegion.all
                                ? t.all
                                : item == ChannelRegion.congo
                                ? t.congoChannels
                                : t.internationalChannels,
                          ),
                          selected: region == item,
                          onSelected: (_) => setState(() => region = item),
                        ),
                      ),
                    for (final item in categories)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FilterChip(
                          label: Text(item),
                          selected: category == item,
                          onSelected: (selected) =>
                              setState(() => category = selected ? item : null),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: results.isEmpty
                    ? Center(child: Text(t.noResults))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: results.length,
                        itemBuilder: (_, index) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: ChannelCard(channel: results[index]),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class HomeChannelSections extends ConsumerWidget {
  const HomeChannelSections({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(channelsProvider)
      .when(
        loading: () => const SizedBox(
          height: 120,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (_, _) => const SizedBox.shrink(),
        data: (feed) {
          final featured = feed.channels
              .where((c) => c.isFeatured)
              .take(6)
              .toList();
          final congo = feed.channels
              .where((c) => c.countryCode == 'CD')
              .take(8)
              .toList();
          final international = feed.channels
              .where((c) => c.countryCode != null && c.countryCode != 'CD')
              .take(8)
              .toList();
          return Column(
            children: [
              _HomeChannelRow(
                title: AppLocalizations.of(context).featuredChannels,
                channels: featured,
              ),
              _HomeChannelRow(
                title: AppLocalizations.of(context).congoChannels,
                channels: congo,
              ),
              _HomeChannelRow(
                title: AppLocalizations.of(context).internationalChannels,
                channels: international,
              ),
            ],
          );
        },
      );
}

class _HomeChannelRow extends StatelessWidget {
  const _HomeChannelRow({required this.title, required this.channels});
  final String title;
  final List<Channel> channels;
  @override
  Widget build(BuildContext context) {
    if (channels.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            TextButton(
              onPressed: () => context.push('/channels/search'),
              child: Text(AppLocalizations.of(context).viewAll),
            ),
          ],
        ),
        SizedBox(
          height: 150,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: channels.length,
            itemBuilder: (_, i) {
              final c = channels[i];
              return SizedBox(
                width: 140,
                child: Card(
                  child: InkWell(
                    onTap: () => context.push('/channel/${c.slug}', extra: c),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          Expanded(child: _ChannelLogo(channel: c, size: 64)),
                          Text(
                            c.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            c.countryCode ?? '',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<void> _refreshChannels(WidgetRef ref) async {
  await ref.read(channelRepositoryProvider).fetchFeed(forceRefresh: true);
  ref.invalidate(channelsProvider);
  await ref.read(channelsProvider.future);
}

class _ChannelCatalog extends StatelessWidget {
  const _ChannelCatalog({required this.feed});
  final ChannelFeed feed;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final featured = feed.channels.where((c) => c.isFeatured).toList();
    final congo = feed.channels.where((c) => c.countryCode == 'CD').toList();
    final international = feed.channels
        .where((c) => c.countryCode != null && c.countryCode != 'CD')
        .toList();
    final categories = <String, List<Channel>>{};
    for (final channel in feed.channels) {
      final key = channel.categoryName ?? channel.category;
      if (key != null && key.isNotEmpty) {
        categories.putIfAbsent(key, () => []).add(channel);
      }
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (feed.isStale)
          Chip(
            avatar: const Icon(Icons.history, size: 18),
            label: Text(t.latestAvailableData),
          ),
        if (featured.isNotEmpty)
          _ChannelSection(title: t.featuredChannels, channels: featured),
        if (congo.isNotEmpty)
          _ChannelSection(title: t.congoChannels, channels: congo),
        if (international.isNotEmpty)
          _ChannelSection(
            title: t.internationalChannels,
            channels: international,
          ),
        ...categories.entries.map(
          (entry) => _ChannelSection(title: entry.key, channels: entry.value),
        ),
        if (featured.isEmpty &&
            congo.isEmpty &&
            international.isEmpty &&
            categories.isEmpty)
          _ChannelSection(title: t.liveChannels, channels: feed.channels),
      ],
    );
  }
}

class _ChannelSection extends StatelessWidget {
  const _ChannelSection({required this.title, required this.channels});
  final String title;
  final List<Channel> channels;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      ...channels.map(
        (channel) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ChannelCard(channel: channel),
        ),
      ),
    ],
  );
}

class ChannelCard extends ConsumerWidget {
  const ChannelCard({super.key, required this.channel});
  final Channel channel;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final current = channel.currentProgram;
    final favoriteId = 'channel:${channel.stableId}';
    final isFavorite = ref.watch(favoritesProvider).contains(favoriteId);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/channel/${channel.slug}', extra: channel),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ChannelLogo(channel: channel, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            channel.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          onPressed: () => ref
                              .read(favoritesProvider.notifier)
                              .toggle(favoriteId),
                          icon: Icon(
                            isFavorite ? Icons.favorite : Icons.favorite_border,
                          ),
                          tooltip: isFavorite
                              ? t.removeFavorite
                              : t.addFavorite,
                        ),
                      ],
                    ),
                    if (channel.countryCode != null ||
                        channel.categoryName != null)
                      Text(
                        [
                          channel.countryCode,
                          channel.categoryName,
                        ].whereType<String>().join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _StatusChip(channel: channel),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      current?.title.resolve(
                            Localizations.localeOf(context).languageCode,
                          ) ??
                          (channel.isMaintenance
                              ? t.channelMaintenance
                              : t.channelOffline),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (channel.nextProgram != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        '${t.nextProgram}: ${channel.nextProgram!.title.resolve(Localizations.localeOf(context).languageCode)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton.tonalIcon(
                        onPressed: () => context.push(
                          '/channel/${channel.slug}',
                          extra: channel,
                        ),
                        icon: Icon(
                          channel.isLive
                              ? Icons.play_arrow
                              : Icons.info_outline,
                        ),
                        label: Text(channel.isLive ? t.watch : t.viewSchedule),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChannelPlayerScreen extends ConsumerStatefulWidget {
  const ChannelPlayerScreen({super.key, required this.slug});
  final String slug;
  @override
  ConsumerState<ChannelPlayerScreen> createState() => _ChannelPlayerState();
}

class _ChannelPlayerState extends ConsumerState<ChannelPlayerScreen> {
  Timer? _statusTimer;
  @override
  void initState() {
    super.initState();
    _statusTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => ref.invalidate(channelDetailsProvider(widget.slug)),
    );
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cached = GoRouterState.of(context).extra;
    final state = ref.watch(channelDetailsProvider(widget.slug));
    return Scaffold(
      appBar: AppBar(
        title: Text(cached is Channel ? cached.name : widget.slug),
      ),
      body: state.when(
        loading: () => cached is Channel
            ? _PlayerContent(channel: cached)
            : const Center(child: CircularProgressIndicator()),
        error: (_, _) => _Message(
          text: t.serverUnavailable,
          retryLabel: t.retry,
          retry: () => ref.invalidate(channelDetailsProvider(widget.slug)),
        ),
        data: (channel) => _PlayerContent(
          channel: channel,
          onRetry: () => ref.invalidate(channelDetailsProvider(widget.slug)),
        ),
      ),
    );
  }
}

class _PlayerContent extends StatelessWidget {
  const _PlayerContent({required this.channel, this.onRetry});
  final Channel channel;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    return ListView(
      children: [
        if (channel.isLive)
          CommonVideoPlayer(
            url: channel.streamUrl,
            purpose: MediaPurpose.live,
            channelId: channel.id,
            channelSlug: channel.provider == 'chbp' ? channel.slug : null,
            channelLanguage: channel.language,
            httpHeaders: channel.httpHeaders,
          )
        else
          AspectRatio(
            aspectRatio: 16 / 9,
            child: ColoredBox(
              color: const Color(0xFF0A192F),
              child: _Message(
                text: channel.isMaintenance
                    ? t.channelMaintenance
                    : t.channelOffline,
                textColor: Colors.white,
                retryLabel: t.retry,
                retry: onRetry,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _ChannelLogo(channel: channel, size: 54),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      channel.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  _StatusChip(channel: channel),
                ],
              ),
              if (channel.currentProgram != null) ...[
                const SizedBox(height: 22),
                Text(
                  t.currentProgram,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Text(
                  channel.currentProgram!.title.resolve(locale),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
              if (channel.nextProgram != null) ...[
                const SizedBox(height: 18),
                Text(
                  t.nextProgram,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Text(channel.nextProgram!.title.resolve(locale)),
              ],
              if (channel.description.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(channel.description),
              ],
              if (channel.countryCode != null ||
                  channel.categoryName != null) ...[
                const SizedBox(height: 12),
                Text(
                  [
                    channel.countryCode,
                    channel.categoryName,
                  ].whereType<String>().join(' · '),
                ),
              ],
              if (AppConfig.enableRealtime &&
                  AppConfig.realtimeUrl.isNotEmpty) ...[
                const SizedBox(height: 18),
                RealtimePanel(channel: channel),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class RealtimePanel extends StatefulWidget {
  const RealtimePanel({super.key, required this.channel});
  final Channel channel;
  @override
  State<RealtimePanel> createState() => _RealtimePanelState();
}

class _RealtimePanelState extends State<RealtimePanel> {
  late final RealtimeController controller;
  @override
  void initState() {
    super.initState();
    final program = widget.channel.currentProgram;
    controller = RealtimeController(
      WebSocketService(AppConfig.realtimeUrl),
      channelId: widget.channel.stableId,
      targetType: program == null ? 'live_channel' : 'program',
      targetId: program == null ? widget.channel.stableId : program.id,
    );
    controller.start();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final state = controller.state;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((state.viewerCount ?? 0) > 0)
              Text('👁 ${state.viewerCount} ${t.viewersOnChbp}'),
            const SizedBox(height: 10),
            Text(
              widget.channel.currentProgram == null
                  ? t.yourOpinionLive
                  : t.currentProgram,
            ),
            Wrap(
              spacing: 12,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.thumb_up_outlined),
                  label: Text('${state.likes}'),
                  onPressed: () => controller.reaction(LiveReaction.like),
                ),
                ActionChip(
                  avatar: const Icon(Icons.thumb_down_outlined),
                  label: Text('${state.dislikes}'),
                  onPressed: () => controller.reaction(LiveReaction.dislike),
                ),
                PopupMenuButton<String?>(
                  tooltip: t.subtitles,
                  onSelected: controller.subtitles,
                  itemBuilder: (_) => [
                    PopupMenuItem(value: null, child: Text(t.subtitlesOff)),
                    const PopupMenuItem(value: 'fr', child: Text('Français')),
                    const PopupMenuItem(value: 'en', child: Text('English')),
                    const PopupMenuItem(value: 'ru', child: Text('Русский')),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.closed_caption),
                    label: Text(
                      state.subtitleLanguage?.toUpperCase() ?? t.subtitlesOff,
                    ),
                  ),
                ),
              ],
            ),
            if (state.subtitleText?.isNotEmpty == true)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  state.subtitleText!,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ChannelLogo extends StatelessWidget {
  const _ChannelLogo({required this.channel, required this.size});
  final Channel channel;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: channel.logoUrl == null
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            child: const Icon(Icons.live_tv),
          )
        : Image.network(
            channel.logoUrl!,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.live_tv),
          ),
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.channel});
  final Channel channel;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Chip(
      avatar: Icon(
        Icons.circle,
        size: 10,
        color: channel.isLive ? Colors.red : Colors.grey,
      ),
      label: Text(
        channel.isLive
            ? t.live
            : channel.isMaintenance
            ? t.maintenanceStatus
            : t.offlineStatus,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    this.retryLabel,
    this.retry,
    this.textColor,
  });
  final String text;
  final String? retryLabel;
  final VoidCallback? retry;
  final Color? textColor;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.live_tv_outlined, size: 42, color: textColor),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: textColor),
          ),
          if (retry != null) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: retry, child: Text(retryLabel ?? '')),
          ],
        ],
      ),
    ),
  );
}
