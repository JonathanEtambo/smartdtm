import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../client_features/presentation/client_features_screens.dart';
import '../../home/presentation/screens.dart' show ReplaysScreen;
import '../../replays/presentation/hosted_home_preview.dart';
import '../../replays/presentation/replay_providers.dart';
import '../../replays/presentation/vod_playlists.dart';
import '../../replays/presentation/thoughts_screen.dart';
import '../../replays/presentation/my_dtm_screen.dart';
import '../data/youtube_repository.dart';
import 'youtube_player_screen.dart';
import 'smartdtm_welcome_panel.dart';

enum YoutubeSection { home, live, replays, channels }

bool _confirmedLive(Map<String, dynamic> item) =>
    item['broadcast_type'] == 'live' && item['stale'] != true;

final _nextProgramProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final response = await ref
      .watch(apiClientProvider)
      .get('/programs', query: {'upcoming': '1', 'per_page': '1'});
  if (response.data is! List) throw const FormatException('Invalid programs');
  for (final value in response.data as List) {
    if (value is Map) return Map<String, dynamic>.from(value);
  }
  return null;
});

class _NextProgram extends ConsumerWidget {
  const _NextProgram();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(_nextProgramProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [Color(0xFF10243E), Color(0xFF193A5B)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.event_available_outlined,
              color: Color(0xFFD6B56C),
              size: 29,
            ),
            const SizedBox(height: 18),
            const Text(
              'À VENIR',
              style: TextStyle(
                color: Color(0xFFD6B56C),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Prochain programme',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            state.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text(
                'Programme indisponible pour le moment.',
                style: TextStyle(color: Color(0xFFD6E0EB)),
              ),
              data: (program) {
                if (program == null) {
                  return const Text(
                    'Aucun programme à venir.',
                    style: TextStyle(color: Color(0xFFD6E0EB)),
                  );
                }
                final start = DateTime.tryParse('${program['start_at'] ?? ''}');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${program['title'] ?? 'Programme'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [
                        if (start != null)
                          DateFormat(
                            'dd/MM/yyyy · HH:mm',
                          ).format(start.toLocal()),
                        if ('${program['venue'] ?? ''}'.trim().isNotEmpty)
                          '${program['venue']}',
                      ].join(' · '),
                      style: const TextStyle(
                        color: Color(0xFFD6E0EB),
                        height: 1.4,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

String _videoDetails(Map<String, dynamic> item) {
  final parts = <String>[
    item['broadcast_type'] == 'live' ? 'EN DIRECT' : youtubeStateLabel(item),
  ];
  final published = DateTime.tryParse('${item['published_at'] ?? ''}');
  if (published != null) {
    parts.add(DateFormat('dd/MM/yyyy').format(published.toLocal()));
  }
  final duration = int.tryParse('${item['duration'] ?? ''}') ?? 0;
  if (duration > 0) {
    final hours = duration ~/ 3600;
    final minutes = (duration % 3600) ~/ 60;
    final seconds = duration % 60;
    parts.add(
      hours > 0
          ? '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}'
          : '$minutes:${seconds.toString().padLeft(2, '0')}',
    );
  }
  final channelName = '${item['channel_name'] ?? ''}'.trim();
  final churchName = '${item['church_name'] ?? ''}'.trim();
  if (channelName.isNotEmpty) parts.add(channelName);
  if (churchName.isNotEmpty && churchName != channelName) parts.add(churchName);
  return parts.join(' · ');
}

class YoutubeCatalogScreen extends ConsumerStatefulWidget {
  const YoutubeCatalogScreen({
    super.key,
    required this.section,
    this.active = true,
    this.channelId,
    this.channelDescription,
    this.onOpenVideos,
    this.onOpenLive,
  });
  final YoutubeSection section;
  final bool active;
  final String? channelId, channelDescription;
  final VoidCallback? onOpenVideos, onOpenLive;
  @override
  ConsumerState<YoutubeCatalogScreen> createState() => _YoutubeCatalogState();
}

class _YoutubeCatalogState extends ConsumerState<YoutubeCatalogScreen>
    with WidgetsBindingObserver {
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _channels = [];
  bool _loading = true, _error = false, _stale = false, _more = false;
  int _page = 1, _generation = 0;
  String _search = '';
  String? _church;
  static const int _homeTenant = 0;
  Timer? _poll, _debounce;
  bool _foreground = true;
  bool? _routeCurrent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (_routeCurrent == false &&
        current &&
        widget.active &&
        widget.section == YoutubeSection.home) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active) _load();
      });
    }
    _routeCurrent = current;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.active) {
      if (widget.section == YoutubeSection.replays) {
        _refreshHosted();
      } else {
        _load();
      }
    }
    _poll = Timer.periodic(const Duration(seconds: 60), (_) {
      if (widget.active &&
          _foreground &&
          ModalRoute.of(context)?.isCurrent != false &&
          !_loading &&
          [YoutubeSection.home, YoutubeSection.live].contains(widget.section)) {
        _load();
      }
    });
  }

  @override
  void didUpdateWidget(covariant YoutubeCatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      if (widget.section == YoutubeSection.replays) {
        _refreshHosted();
      } else {
        _load();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && widget.active && !_loading) {
      if (widget.section == YoutubeSection.replays) {
        _refreshHosted();
      } else {
        _load();
      }
    }
  }

  void _refreshHosted() {
    ref.invalidate(replayCatalogueProvider);
    ref.invalidate(vodPlaylistsProvider);
  }

  Future<void> _load({bool append = false}) async {
    if (widget.section == YoutubeSection.replays) return;
    if (widget.section == YoutubeSection.home && !append) {
      _refreshHosted();
      ref.invalidate(_nextProgramProvider);
    }
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final repo = ref.read(youtubeRepositoryProvider);
      final nextPage = append ? _page + 1 : 1;
      final query = <String, String>{
        'page': '$nextPage',
        'per_page': '20',
        if (_church != null) 'church_id': _church!,
        if (_search.isNotEmpty) 'q': _search,
        if (widget.channelId != null) 'channel_id': widget.channelId!,
      };
      YoutubePage result;
      if (widget.section == YoutubeSection.home) {
        Future<YoutubePage?> available(Future<YoutubePage> request) async {
          try {
            return await request;
          } catch (_) {
            return null;
          }
        }

        final lists = await Future.wait([
          available(repo.list('/live', query: {'per_page': '6'})),
          available(
            repo.list('/videos', query: {'per_page': '2', 'type': 'upcoming'}),
          ),
        ]);
        final activeLives =
            lists[0]?.items.where(_confirmedLive).toList() ?? [];
        final upcoming = lists[1]?.items ?? [];
        result = YoutubePage(
          [
            {'heading': 'Directs en cours'},
            if (lists[0] == null)
              {'notice': 'Les directs sont temporairement indisponibles.'}
            else if (activeLives.isEmpty)
              {'notice': 'Aucun direct en cours pour le moment.'},
            ...activeLives,
            if (upcoming.isNotEmpty) {'heading': 'Directs programmés'},
            ...upcoming,
          ],
          {'stale': lists.whereType<YoutubePage>().any((p) => p.stale)},
        );
      } else {
        final resource = switch (widget.section) {
          YoutubeSection.live => '/live',
          YoutubeSection.channels => '/channels',
          _ => '/videos',
        };
        result = await repo.list(resource, query: query);
        if (widget.section == YoutubeSection.live) {
          final upcoming = await repo.list(
            '/videos',
            query: {'per_page': '20', 'type': 'upcoming'},
          );
          final active = result.items.where(_confirmedLive).toList();
          final scheduled = upcoming.items
              .where(
                (item) =>
                    item['broadcast_type'] == 'upcoming' &&
                    item['stale'] != true,
              )
              .toList();
          debugPrint(
            '[SMARTDTM_FLUTTER] live_items_received=${result.items.length}',
          );
          result = YoutubePage([
            {'heading': 'En cours'},
            if (active.isEmpty)
              {'notice': 'Aucun direct en cours pour le moment.'},
            ...active,
            {'heading': 'Programmés'},
            if (scheduled.isEmpty)
              {'notice': 'Aucun direct programmé pour le moment.'},
            ...scheduled,
            {'hosted_replays_link': true},
          ], result.meta);
        }
      }
      if (_channels.isEmpty && widget.section == YoutubeSection.replays) {
        final channels = <Map<String, dynamic>>[];
        var page = 1;
        while (true) {
          final batch = await repo.list(
            '/channels',
            query: {'per_page': '50', 'page': '$page'},
          );
          channels.addAll(batch.items);
          if (!batch.hasMore || page++ >= 100) break;
        }
        if (mounted && generation == _generation) _channels = channels;
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = append ? [..._items, ...result.items] : result.items;
        _page = nextPage;
        _more = result.hasMore;
        _stale = result.stale;
        _loading = false;
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _error = true;
          _loading = false;
          _stale = _items.isNotEmpty;
        });
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _poll?.cancel();
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _open(Map<String, dynamic> item) {
    final isChannel =
        widget.section == YoutubeSection.channels ||
        item['channel_card'] == true;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => isChannel
            ? YoutubeChannelScreen(channel: item)
            : YoutubePlayerScreen(id: '${item['id']}'),
      ),
    );
  }

  Widget _homeHeader(BuildContext context) => SmartDtmWelcomePanel(
    onVideos:
        widget.onOpenVideos ??
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const ReplaysScreen())),
    onLive:
        widget.onOpenLive ??
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                const YoutubeCatalogScreen(section: YoutubeSection.live),
          ),
        ),
  );

  Widget _myDtmHighlight(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 620;
    return Container(
      padding: EdgeInsets.all(compact ? 22 : 30),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          colors: [Color(0xFF09203F), Color(0xFF1B486D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Flex(
        direction: compact ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          if (compact) Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('VOTRE ESPACE PERSONNEL', style: TextStyle(color: Color(0xFFE5BB75), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
                const SizedBox(height: 10),
                Text('My DTM', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('Découvrez les pensées de votre église, partagez une demande de prière et retrouvez votre profil.', style: TextStyle(color: Color(0xFFD5E3F1), height: 1.5)),
              ],
            ) else Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('VOTRE ESPACE PERSONNEL', style: TextStyle(color: Color(0xFFE5BB75), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
                const SizedBox(height: 10),
                Text('My DTM', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('Découvrez les pensées de votre église, partagez une demande de prière et retrouvez votre profil.', style: TextStyle(color: Color(0xFFD5E3F1), height: 1.5)),
              ],
            ),
          ),
          if (compact) const SizedBox(height: 20) else const SizedBox(width: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE5BB75), foregroundColor: const Color(0xFF09203F)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MyDtmScreen())),
            icon: const Icon(Icons.person_outline),
            label: const Text('Ouvrir My DTM'),
          ),
        ],
      ),
    );
  }

  Widget _liveHeader(BuildContext context) {
    final count = _items.where(_confirmedLive).length;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF071321), Color(0xFF173B61)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 570;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'EN DIRECT',
                style: TextStyle(
                  color: Color(0xFFD6B56C),
                  letterSpacing: 1.5,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Vivez les directs de votre église',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 25 : 32,
                  fontWeight: FontWeight.w800,
                  height: 1.16,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                count > 0
                    ? '$count direct${count > 1 ? 's' : ''} en cours'
                    : 'Retrouvez ici les directs en cours et programmés.',
                style: const TextStyle(color: Color(0xFFD0DDEA), height: 1.4),
              ),
            ],
          );
          return Flex(
            direction: compact ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: compact
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (!compact)
                const Icon(
                  Icons.live_tv_rounded,
                  color: Color(0xFFD6B56C),
                  size: 54,
                ),
              if (!compact) const SizedBox(width: 22),
              if (compact)
                const Icon(
                  Icons.live_tv_rounded,
                  color: Color(0xFFD6B56C),
                  size: 42,
                ),
              if (compact) const SizedBox(height: 14),
              if (compact) copy else Expanded(child: copy),
            ],
          );
        },
      ),
    );
  }

  Widget _liveCard(Map<String, dynamic> item) => LayoutBuilder(
    builder: (context, constraints) {
      final horizontal = constraints.maxWidth >= 680;
      final live = _confirmedLive(item);
      final thumbnail = item['thumbnail_url'];
      final image = AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: const Color(0xFF071321),
              child: thumbnail is String
                  ? Image.network(
                      thumbnail,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.live_tv,
                        color: Colors.white54,
                        size: 56,
                      ),
                    )
                  : const Icon(Icons.live_tv, color: Colors.white54, size: 56),
            ),
            const Center(
              child: Icon(
                Icons.play_circle_fill_rounded,
                color: Color(0xFFD6B56C),
                size: 54,
              ),
            ),
          ],
        ),
      );
      final details = Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: live ? const Color(0xFFE53935) : const Color(0xFFD6B56C),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                live ? 'EN DIRECT' : 'PROGRAMMÉ',
                style: TextStyle(
                  color: live ? Colors.white : const Color(0xFF071321),
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${item['title'] ?? ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _videoDetails(item),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFD0DDEA), height: 1.4),
            ),
            if (live) Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${item['smartdtm_view_count'] ?? 0} vues du direct sur SmartDTM',
                style: const TextStyle(color: Color(0xFFB8CBE1), fontSize: 12)),
            ),
            const SizedBox(height: 16),
            Text(
              live ? 'Regarder maintenant  →' : 'Voir les détails  →',
              style: const TextStyle(
                color: Color(0xFFD6B56C),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
      return Card(
        margin: const EdgeInsets.only(bottom: 14),
        elevation: 0,
        color: const Color(0xFF10243E),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: InkWell(
          onTap: () => _open(item),
          child: horizontal
              ? Row(
                  children: [
                    SizedBox(width: constraints.maxWidth * .42, child: image),
                    Expanded(child: details),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [image, details],
                ),
        ),
      );
    },
  );

  Widget _homeHighlights() => LayoutBuilder(
    builder: (context, constraints) {
      final announcements = ClientHomeBanner(
        tenant: _homeTenant,
        refresh: _generation,
        active: widget.active,
      );
      final church = ClientChurchSummary(
        tenant: _homeTenant,
        refresh: _generation,
      );
      if (constraints.maxWidth < 960) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            church,
            const SizedBox(height: 24),
            announcements,
            const _NextProgram(),
          ],
        );
      }
      return Padding(
        padding: const EdgeInsets.only(top: 26),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: announcements),
            const SizedBox(width: 22),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [church, const _NextProgram()],
              ),
            ),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    if (widget.section == YoutubeSection.replays) {
      return widget.active ? const ReplaysScreen() : const SizedBox.shrink();
    }
    final title = switch (widget.section) {
      YoutubeSection.home => 'SmartDTM',
      YoutubeSection.live => 'En direct',
      YoutubeSection.replays => 'Vidéos et rediffusions',
      YoutubeSection.channels => 'Églises et chaînes',
    };
    final churches = <String, String>{
      for (final c in _channels)
        if (c['church_id'] != null)
          '${c['church_id']}': '${c['church_name'] ?? c['name']}',
    };
    final featuredLive = widget.section == YoutubeSection.home
        ? _items.where(_confirmedLive).firstOrNull
        : null;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1320),
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: MediaQuery.sizeOf(context).width >= 900 ? 30 : 16,
                  vertical: MediaQuery.sizeOf(context).width >= 900 ? 26 : 16,
                ),
                children: [
                  if (widget.section == YoutubeSection.home)
                    _homeHeader(context)
                  else if (widget.section == YoutubeSection.live)
                    _liveHeader(context)
                  else
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  if (widget.section != YoutubeSection.home &&
                      widget.section != YoutubeSection.live) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Cultes et enseignements',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (widget.channelDescription?.isNotEmpty == true)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        widget.channelDescription!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  if (widget.section == YoutubeSection.home) ...[
                    _homeHighlights(),
                    const SizedBox(height: 20),
                    _myDtmHighlight(context),
                    const SizedBox(height: 20),
                    ThoughtsHomeSection(refresh: _generation),
                  ],
                  if (widget.section == YoutubeSection.replays) ...[
                    const SizedBox(height: 12),
                    ListTile(
                      leading: const Icon(Icons.playlist_play),
                      title: const Text('Playlists'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlaylistsScreen(
                            tenant:
                                int.tryParse(
                                  _church ??
                                      '${_channels.firstOrNull?['church_id'] ?? ''}',
                                ) ??
                                1,
                          ),
                        ),
                      ),
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            TextField(
                              key: const Key('youtube-search'),
                              decoration: const InputDecoration(
                                labelText: 'Rechercher une rediffusion',
                                prefixIcon: Icon(Icons.search),
                              ),
                              onChanged: (value) {
                                _debounce?.cancel();
                                _debounce = Timer(
                                  const Duration(milliseconds: 400),
                                  () {
                                    _search = value.trim();
                                    _load();
                                  },
                                );
                              },
                            ),
                            DropdownButtonFormField<String>(
                              value: _church,
                              decoration: const InputDecoration(
                                labelText: 'Église',
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text('Toutes les églises'),
                                ),
                                ...churches.entries.map(
                                  (e) => DropdownMenuItem(
                                    value: e.key,
                                    child: Text(
                                      e.value,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                _church = value;
                                _load();
                              },
                              isExpanded: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_error)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            const Text(
                              'Impossible d’actualiser le catalogue. Vérifiez votre connexion.',
                            ),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Réessayer'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_stale)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Certaines données sont anciennes ou la synchronisation est limitée. Consultez le statut de chaque vidéo.',
                        ),
                      ),
                    ),
                  if (_loading && _items.isEmpty)
                    const YoutubeLoadingSkeleton(),
                  if (widget.section != YoutubeSection.home &&
                      !_loading &&
                      !_error &&
                      (_items.isEmpty ||
                          _items.every((i) => i.containsKey('heading'))))
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          widget.section == YoutubeSection.live
                              ? 'Aucun direct en cours pour le moment.'
                              : 'Aucun contenu publié pour le moment.',
                        ),
                      ),
                    ),
                  ..._items.map((item) {
                    if (item['client_actions'] == true) {
                      return ClientHomeActions(tenant: _homeTenant);
                    }
                    if (item['hosted_preview'] == true) {
                      return const HostedHomePreview();
                    }
                    if (item['hosted_replays_link'] == true) {
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.replay),
                          title: const Text('Rediffusions du site'),
                          subtitle: const Text(
                            'Vidéos originales publiées sur notre site',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ReplaysScreen(),
                            ),
                          ),
                        ),
                      );
                    }
                    if (item['notice'] != null) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('${item['notice']}'),
                        ),
                      );
                    }
                    if (item['heading'] != null) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 24, bottom: 8),
                        child: Text(
                          '${item['heading']}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      );
                    }
                    if (widget.section == YoutubeSection.live) {
                      return _liveCard(item);
                    }
                    if (identical(item, featuredLive)) {
                      final thumbnail = item['thumbnail_url'];
                      return Card(
                        child: InkWell(
                          onTap: () => _open(item),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AspectRatio(
                                aspectRatio: 16 / 9,
                                child: thumbnail is String
                                    ? Image.network(
                                        thumbnail,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(Icons.live_tv, size: 64),
                                      )
                                    : const Icon(Icons.live_tv, size: 64),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Chip(label: Text('EN DIRECT')),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${item['title'] ?? ''}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${item['church_name'] ?? item['channel_name'] ?? ''}',
                                    ),
                                    const SizedBox(height: 12),
                                    const Text('Regarder le direct →'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final isChannel =
                        widget.section == YoutubeSection.channels ||
                        item['channel_card'] == true;
                    final thumbnail =
                        item[isChannel ? 'logo_url' : 'thumbnail_url'];
                    final safeItem = _error ? {...item, 'stale': true} : item;
                    return Card(
                      color: Theme.of(
                        context,
                      ).colorScheme.surface.withValues(alpha: .94),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(12),
                        leading: SizedBox(
                          width: 88,
                          height: 64,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: thumbnail is String
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          thumbnail,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(Icons.video_library),
                                        ),
                                      )
                                    : const Icon(Icons.video_library),
                              ),
                              if (!isChannel &&
                                  item['broadcast_type'] == 'live' &&
                                  item['channel_logo_url'] is String)
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: CircleAvatar(
                                    radius: 13,
                                    backgroundImage: NetworkImage(
                                      item['channel_logo_url'] as String,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        title: Text(
                          '${item[isChannel ? 'name' : 'title'] ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          isChannel
                              ? '${item['church_name'] ?? 'Chaîne YouTube'}'
                              : _videoDetails(safeItem),
                        ),
                        trailing: isChannel
                            ? const Icon(Icons.chevron_right)
                            : const Icon(Icons.play_circle_outline),
                        onTap: () => _open(item),
                      ),
                    );
                  }),
                  if (widget.section == YoutubeSection.home) ...[
                    const HostedHomePreview(),
                    ClientHomeActions(tenant: _homeTenant),
                  ],
                  if (_more)
                    TextButton(
                      onPressed: _loading ? null : () => _load(append: true),
                      child: const Text('Afficher la suite'),
                    ),
                  if (_loading && _items.isNotEmpty)
                    const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class YoutubeChannelScreen extends StatefulWidget {
  const YoutubeChannelScreen({super.key, required this.channel});
  final Map<String, dynamic> channel;
  @override
  State<YoutubeChannelScreen> createState() => _YoutubeChannelState();
}

class _YoutubeChannelState extends State<YoutubeChannelScreen> {
  bool _live = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${widget.channel['name']}')),
    body: Column(
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Rediffusions')),
            ButtonSegment(value: true, label: Text('Directs')),
          ],
          selected: {_live},
          onSelectionChanged: (v) => setState(() => _live = v.first),
        ),
        Expanded(
          child: YoutubeCatalogScreen(
            key: ValueKey(_live),
            section: _live ? YoutubeSection.live : YoutubeSection.replays,
            channelId: '${widget.channel['id']}',
            channelDescription: '${widget.channel['description'] ?? ''}',
          ),
        ),
      ],
    ),
  );
}

class YoutubeLoadingSkeleton extends StatefulWidget {
  const YoutubeLoadingSkeleton({super.key});
  @override
  State<YoutubeLoadingSkeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<YoutubeLoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Chargement du catalogue',
    child: AnimatedBuilder(
      animation: _controller,
      builder: (_, __) => Column(
        children: List.generate(
          3,
          (_) => Container(
            height: 90,
            margin: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: const [Colors.white10, Colors.white24, Colors.white10],
                stops: [0, .2 + _controller.value * .6, 1],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
