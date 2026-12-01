import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_assets.dart';
import '../../../app/theme/app_colors.dart';
import '../../replays/presentation/vod_playlists.dart';
import '../../replays/data/member_account.dart';
import '../../replays/presentation/member_video_player.dart';
import '../../youtube/presentation/youtube_player_screen.dart';
import '../data/client_features_repository.dart';

String _text(BuildContext context, String fr, String en, String ru) =>
    switch (Localizations.localeOf(context).languageCode) {
      'en' => en,
      'ru' => ru,
      _ => fr,
    };

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

class _FeatureHero extends StatelessWidget {
  const _FeatureHero({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String eyebrow, title, subtitle;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(26),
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
        final compact = constraints.maxWidth < 560;
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: const TextStyle(
                color: AppColors.premiumGold,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              title,
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 25 : 31,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              subtitle,
              style: const TextStyle(color: Color(0xFFD0DDEA), height: 1.5),
            ),
          ],
        );
        final mark = Container(
          width: compact ? 52 : 72,
          height: compact ? 52 : 72,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(
            icon,
            color: AppColors.premiumGold,
            size: compact ? 28 : 36,
          ),
        );
        return compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [mark, const SizedBox(height: 18), copy],
              )
            : Row(
                children: [
                  mark,
                  const SizedBox(width: 22),
                  Expanded(child: copy),
                ],
              );
      },
    ),
  );
}

class AnnouncementCarousel extends StatefulWidget {
  const AnnouncementCarousel({
    super.key,
    required this.items,
    required this.tenant,
    this.active = true,
  });
  final List<Map<String, dynamic>> items;
  final int tenant;
  final bool active;
  @override
  State<AnnouncementCarousel> createState() => _AnnouncementCarouselState();
}

class _AnnouncementCarouselState extends State<AnnouncementCarousel>
    with WidgetsBindingObserver {
  final PageController _controller = PageController();
  Timer? _timer;
  int _pauseTicks = 0;
  int _index = 0;
  bool _foreground = true;
  final Set<String> _preloaded = {};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_pauseTicks > 0) {
        _pauseTicks--;
        return;
      }
      if (!mounted ||
          widget.items.length < 2 ||
          !widget.active ||
          !_foreground ||
          !TickerMode.of(context) ||
          MediaQuery.disableAnimationsOf(context) ||
          !_controller.hasClients) {
        return;
      }
      _controller.animateToPage(
        (_index + 1) % widget.items.length,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _preload(_index);
    });
  }

  void _preload(int index) {
    if (widget.items.isEmpty) return;
    for (final offset in [0, 1]) {
      final image =
          '${widget.items[(index + offset) % widget.items.length]['image_url'] ?? ''}';
      if (Uri.tryParse(image)?.scheme == 'https' && _preloaded.add(image)) {
        precacheImage(
          NetworkImage(image),
          context,
        ).then((_) {}, onError: (_) {});
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _manual(int page) {
    _pauseTicks = 2;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _action(String value) async {
    if (RegExp(r'^/videos/[1-9][0-9]*$').hasMatch(value)) {
      context.push('/replay/${value.split('/').last}');
    } else if (RegExp(r'^/playlists/[1-9][0-9]*$').hasMatch(value)) {
      _open(
        context,
        VodPlaylistScreen(
          playlist: VodPlaylist(
            int.parse(value.split('/').last),
            'Playlist',
            '',
            0,
            const [],
            null,
            null,
          ),
        ),
      );
    } else if (Uri.tryParse(value)?.scheme == 'https') {
      try {
        await launchUrl(Uri.parse(value), mode: LaunchMode.externalApplication);
      } catch (_) {
        /* no unsafe fallback */
      }
    }
  }

  Future<void> _showAnnouncement(Map<String, dynamic> item) async {
    _pauseTicks = 100000;
    final image = '${item['image_url'] ?? ''}';
    final action = '${item['action_url'] ?? ''}';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final size = MediaQuery.sizeOf(dialogContext);
        return Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: SizedBox(
            width: size.width < 700 ? size.width - 32 : 620,
            height: size.height * .82,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (image.isNotEmpty)
                          SizedBox(
                            height: size.width < 500 ? 180 : 260,
                            child: Image.network(
                              image,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item['category'] ?? 'Annonce'}'
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.premiumGold,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.3,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '${item['title'] ?? ''}',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 18),
                              SelectableText(
                                '${item['description'] ?? ''}',
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  height: 1.65,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Fermer'),
                      ),
                      if (action.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _action(action);
                          },
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('Ouvrir le lien'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    _pauseTicks = 2;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          SizedBox(
            height:
                (constraints.maxWidth < 500
                    ? 250.0
                    : constraints.maxWidth < 760
                    ? 320.0
                    : 380.0) *
                MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
            child: NotificationListener<ScrollStartNotification>(
              onNotification: (notification) {
                if (notification.dragDetails != null) _pauseTicks = 2;
                return false;
              },
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                  },
                ),
                child: PageView.builder(
                  controller: _controller,
                  itemCount: widget.items.length,
                  onPageChanged: (value) {
                    setState(() => _index = value);
                    _preload(value);
                  },
                  itemBuilder: (context, index) {
                    final item = widget.items[index];
                    final image = '${item['image_url'] ?? ''}';
                    return Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _showAnnouncement(item),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (image.isNotEmpty)
                              Image.network(
                                image,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink(),
                              ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: image.isEmpty
                                    ? LinearGradient(
                                        colors: [
                                          Theme.of(
                                            context,
                                          ).colorScheme.primaryContainer,
                                          Theme.of(
                                            context,
                                          ).colorScheme.surfaceContainerHigh,
                                        ],
                                      )
                                    : const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Color(0xDD061630),
                                        ],
                                      ),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.all(
                                constraints.maxWidth < 500 ? 20 : 30,
                              ),
                              child: AnimatedSwitcher(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 280),
                                child: Column(
                                  key: ValueKey(
                                    index == _index
                                        ? 'active-$index'
                                        : 'inactive-$index',
                                  ),
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${item['category'] ?? ''}',
                                      style: const TextStyle(
                                        color: Color(0xFFD6B56C),
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.3,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    Text(
                                      '${item['title'] ?? ''}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            color: image.isEmpty
                                                ? Theme.of(context)
                                                      .colorScheme
                                                      .onPrimaryContainer
                                                : Colors.white,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    Text(
                                      '${item['description'] ?? ''}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: image.isEmpty
                                            ? Theme.of(
                                                context,
                                              ).colorScheme.onPrimaryContainer
                                            : Colors.white,
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Text(
                                        'Lire l’annonce  →',
                                        style: TextStyle(
                                          color: image.isEmpty
                                              ? Theme.of(
                                                  context,
                                                ).colorScheme.primary
                                              : Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (widget.items.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: () => _manual(
                      (_index - 1 + widget.items.length) % widget.items.length,
                    ),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Précédent',
                  ),
                  for (var i = 0; i < widget.items.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(3),
                      child: AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 240),
                        width: i == _index ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: i == _index
                              ? Theme.of(context).colorScheme.secondary
                              : Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ),
                  IconButton(
                    onPressed: () =>
                        _manual((_index + 1) % widget.items.length),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    tooltip: 'Suivant',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ClientHomeBanner extends ConsumerStatefulWidget {
  const ClientHomeBanner({
    super.key,
    required this.tenant,
    required this.refresh,
    this.active = true,
  });
  final int tenant, refresh;
  final bool active;
  @override
  ConsumerState<ClientHomeBanner> createState() => _ClientHomeBannerState();
}

class ClientChurchSummary extends ConsumerStatefulWidget {
  const ClientChurchSummary({
    super.key,
    required this.tenant,
    required this.refresh,
  });
  final int tenant, refresh;

  @override
  ConsumerState<ClientChurchSummary> createState() =>
      _ClientChurchSummaryState();
}

class _ClientChurchSummaryState extends ConsumerState<ClientChurchSummary> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ClientChurchSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant != widget.tenant ||
        oldWidget.refresh != widget.refresh) {
      _load();
    }
  }

  void _load() {
    _future = ref.read(clientFeaturesRepositoryProvider).contact(widget.tenant);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Informations de l’église indisponibles. Vérifiez la connexion SmartDTM.',
            ),
          ),
        );
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final church = snapshot.data!;
      final name = '${church['name'] ?? ''}'.trim();
      final description = '${church['description'] ?? ''}'.trim();
      if (name.isEmpty) return const SizedBox.shrink();
      return Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 12,
          ),
          leading: const CircleAvatar(
            backgroundColor: Color(0xFF10243E),
            child: Icon(Icons.church_outlined, color: Color(0xFFD6B56C)),
          ),
          title: Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: description.isEmpty
              ? null
              : Text(description, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              _open(context, ChurchContactScreen(tenant: widget.tenant)),
        ),
      );
    },
  );
}

class _ClientHomeBannerState extends ConsumerState<ClientHomeBanner> {
  late Future<List<Map<String, dynamic>>> _future;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ClientHomeBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant != widget.tenant ||
        oldWidget.refresh != widget.refresh) {
      _load();
    }
  }

  void _load() {
    _future = ref
        .read(clientFeaturesRepositoryProvider)
        .announcements(widget.tenant);
  }

  void _retry() => setState(_load);

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Annonces indisponibles : vérifiez la configuration API ou la connexion.',
              ),
              OutlinedButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        );
      }
      if (!snapshot.hasData || snapshot.data!.isEmpty) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'À la une',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          AnnouncementCarousel(
            items: snapshot.data!,
            tenant: widget.tenant,
            active: widget.active,
          ),
        ],
      );
    },
  );
}

class ClientHomeActions extends ConsumerWidget {
  const ClientHomeActions({super.key, required this.tenant});
  final int tenant;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ActionChip(
          avatar: const Icon(Icons.volunteer_activism_outlined),
          label: Text(
            _text(context, 'Dons et offrandes', 'Donations', 'Пожертвования'),
          ),
          onPressed: () => _open(context, DonationScreen(tenant: tenant)),
        ),
        ActionChip(
          avatar: const Icon(Icons.favorite_outline),
          label: Text(
            _text(
              context,
              'Demande de prière',
              'Prayer request',
              'Молитвенная просьба',
            ),
          ),
          onPressed: () => _open(context, PrayerRequestScreen(tenant: tenant)),
        ),
        ActionChip(
          avatar: const Icon(Icons.contact_phone_outlined),
          label: Text(
            _text(context, 'Nous contacter', 'Contact us', 'Связаться с нами'),
          ),
          onPressed: () => _open(context, ChurchContactScreen(tenant: tenant)),
        ),
      ],
    ),
  );
}

class ClientPlaylistPreview extends ConsumerWidget {
  const ClientPlaylistPreview({
    super.key,
    required this.tenant,
    required this.refresh,
  });
  final int tenant, refresh;
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        key: ValueKey('playlists-$tenant-$refresh'),
        future: ref.read(clientFeaturesRepositoryProvider).playlists(tenant),
        builder: (context, snapshot) {
          final items = snapshot.data ?? [];
          if (items.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _text(context, 'Playlists', 'Playlists', 'Плейлисты'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        _open(context, PlaylistsScreen(tenant: tenant)),
                    child: const Text('Voir tout'),
                  ),
                ],
              ),
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => SizedBox(
                    width: 220,
                    child: Card(
                      child: InkWell(
                        onTap: () => _open(
                          context,
                          PlaylistVideosScreen(
                            tenant: tenant,
                            playlist: items[i],
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.playlist_play),
                              Text(
                                '${items[i]['title']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text('${items[i]['video_count']} vidéos'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
}

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key, required this.tenant});
  final int tenant;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Playlists')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: ref.read(clientFeaturesRepositoryProvider).playlists(tenant),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Playlists indisponibles.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.isEmpty) {
          return const Center(child: Text('Aucune playlist publiée.'));
        }
        return ListView(
          children: [
            for (final item in snapshot.data!)
              ListTile(
                leading: const Icon(Icons.playlist_play),
                title: Text('${item['title']}'),
                subtitle: Text('${item['video_count']} vidéos'),
                onTap: () => _open(
                  context,
                  PlaylistVideosScreen(tenant: tenant, playlist: item),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class PlaylistVideosScreen extends ConsumerWidget {
  const PlaylistVideosScreen({
    super.key,
    required this.tenant,
    required this.playlist,
  });
  final int tenant;
  final Map<String, dynamic> playlist;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text('${playlist['title']}')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: ref
          .read(clientFeaturesRepositoryProvider)
          .playlistVideos(tenant, int.parse('${playlist['id']}')),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Vidéos indisponibles.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.isEmpty) {
          return const Center(child: Text('Aucune vidéo disponible.'));
        }
        return ListView(
          children: [
            for (final video in snapshot.data!)
              ListTile(
                leading: SizedBox(
                  width: 90,
                  child: video['thumbnail_url'] is String
                      ? Image.network(
                          video['thumbnail_url'],
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.play_circle_outline),
                        )
                      : const Icon(Icons.play_circle_outline),
                ),
                title: Text('${video['title']}'),
                subtitle: Text('${video['channel_name']}'),
                onTap: () =>
                    _open(context, YoutubePlayerScreen(id: '${video['id']}')),
              ),
          ],
        );
      },
    ),
  );
}

class ChurchContactScreen extends ConsumerWidget {
  const ChurchContactScreen({super.key, required this.tenant});
  final int tenant;

  Widget _detail(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    VoidCallback? onOpen,
    VoidCallback? onCopy,
  }) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: const Color(0xFFE8EFF7),
            child: Icon(icon, color: const Color(0xFF173B61)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF8C6B36),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
          if (onOpen != null)
            IconButton(
              onPressed: onOpen,
              tooltip: label,
              icon: Icon(
                icon == Icons.place_outlined
                    ? Icons.map_outlined
                    : Icons.open_in_new,
              ),
            ),
          if (onCopy != null)
            IconButton(
              onPressed: onCopy,
              tooltip: 'Copier',
              icon: const Icon(Icons.copy_outlined),
            ),
        ],
      ),
    ),
  );
  Future<void> _launch(BuildContext context, Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Action indisponible sur cet appareil.'),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Action indisponible sur cet appareil.'),
          ),
        );
      }
    }
  }

  Future<void> _copy(BuildContext context, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Information copiée.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text(
        _text(context, 'Nous contacter', 'Contact us', 'Связаться с нами'),
      ),
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: ref.read(clientFeaturesRepositoryProvider).contact(tenant),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Coordonnées indisponibles.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final c = snapshot.data!;
        final phone = '${c['phone'] ?? ''}'.trim(),
            email = '${c['email'] ?? ''}'.trim(),
            address = '${c['address'] ?? ''}'.trim(),
            site = '${c['website'] ?? ''}'.trim();
        final details = <Widget>[
          if (address.isNotEmpty)
            _detail(
              context,
              Icons.place_outlined,
              'Adresse',
              address,
              onOpen: () => _launch(
                context,
                Uri.https('www.google.com', '/maps/search/', {
                  'api': '1',
                  'query': address,
                }),
              ),
              onCopy: () => _copy(context, address),
            ),
          if (phone.isNotEmpty)
            _detail(
              context,
              Icons.call_outlined,
              'Téléphone',
              phone,
              onOpen: () => _launch(
                context,
                Uri(
                  scheme: 'tel',
                  path: phone.replaceAll(RegExp(r'[^+0-9]'), ''),
                ),
              ),
              onCopy: () => _copy(context, phone),
            ),
          if (email.isNotEmpty)
            _detail(
              context,
              Icons.email_outlined,
              'E-mail',
              email,
              onOpen: () =>
                  _launch(context, Uri(scheme: 'mailto', path: email)),
              onCopy: () => _copy(context, email),
            ),
          if ('${c['hours'] ?? ''}'.trim().isNotEmpty)
            _detail(
              context,
              Icons.schedule_outlined,
              'Horaires',
              '${c['hours']}',
            ),
          if (site.isNotEmpty && Uri.tryParse(site)?.scheme == 'https')
            _detail(
              context,
              Icons.language_outlined,
              'Site web',
              site,
              onOpen: () => _launch(context, Uri.parse(site)),
              onCopy: () => _copy(context, site),
            ),
        ];
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1060),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 720;
                return ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 28 : 16,
                    vertical: wide ? 28 : 16,
                  ),
                  children: [
                    Container(
                      padding: EdgeInsets.all(wide ? 32 : 22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF071321), Color(0xFF173B61)],
                        ),
                      ),
                      child: wide
                          ? Row(
                              children: [
                                Image.asset(
                                  AppAssets.appIcon,
                                  width: 92,
                                  height: 92,
                                ),
                                const SizedBox(width: 24),
                                Expanded(child: _contactIntro(context, c)),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Image.asset(
                                  AppAssets.appIcon,
                                  width: 72,
                                  height: 72,
                                ),
                                const SizedBox(height: 20),
                                _contactIntro(context, c),
                              ],
                            ),
                    ),
                    const SizedBox(height: 26),
                    Text(
                      _text(
                        context,
                        'Restons en contact',
                        'Stay in touch',
                        'Оставайтесь на связи',
                      ),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 14),
                    if (details.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'L’église n’a pas encore publié ses coordonnées.',
                        ),
                      ),
                    if (wide) ...[
                      for (var i = 0; i < details.length; i += 2)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: details[i]),
                              const SizedBox(width: 14),
                              Expanded(
                                child: i + 1 < details.length
                                    ? details[i + 1]
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                    ] else ...[
                      for (final detail in details)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: detail,
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
      },
    ),
  );

  Widget _contactIntro(BuildContext context, Map<String, dynamic> c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'SMARTDTM · CONTACT',
        style: TextStyle(
          color: Color(0xFFD6B56C),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
      ),
      const SizedBox(height: 9),
      Text(
        '${c['name'] ?? ''}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 27,
          fontWeight: FontWeight.w800,
        ),
      ),
      if ('${c['description'] ?? ''}'.trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          '${c['description']}',
          style: const TextStyle(color: Color(0xFFD0DDEA), height: 1.4),
        ),
      ],
      const SizedBox(height: 10),
      Image.asset(AppAssets.logo, width: 68, height: 68, fit: BoxFit.contain),
    ],
  );
}

class PrayerRequestScreen extends ConsumerStatefulWidget {
  const PrayerRequestScreen({super.key, required this.tenant});
  final int tenant;
  @override
  ConsumerState<PrayerRequestScreen> createState() =>
      _PrayerRequestScreenState();
}

class _PrayerRequestScreenState extends ConsumerState<PrayerRequestScreen> {
  final _form = GlobalKey<FormState>();
  final _firstName = TextEditingController(),
      _lastName = TextEditingController(),
      _phone = TextEditingController(),
      _email = TextEditingController(),
      _details = TextEditingController(),
      _message = TextEditingController();
  bool _confidential = false,
      _recontact = false,
      _sending = false,
      _sent = false;
  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    _email.dispose();
    _details.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || _sending) return;
    final token = ref.read(memberAccountProvider).token;
    if (token == null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(clientFeaturesRepositoryProvider)
          .sendPrayer(widget.tenant, {
            'first_name': _firstName.text.trim(),
            'last_name': _lastName.text.trim(),
            'phone': _phone.text.trim(),
            'email': _email.text.trim(),
            'message': _message.text.trim(),
            'details': _details.text.trim(),
            'confidential_requested': _confidential,
            'recontact_requested': _recontact,
          }, bearer: token);
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Envoi impossible. Veuillez réessayer plus tard.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        _text(
          context,
          'Demande de prière',
          'Prayer request',
          'Молитвенная просьба',
        ),
      ),
    ),
    body: ListenableBuilder(
      listenable: ref.read(memberAccountProvider),
      builder: (context, _) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 940),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 700;
              Widget pair(Widget first, Widget second) => wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: first),
                        const SizedBox(width: 16),
                        Expanded(child: second),
                      ],
                    )
                  : Column(children: [first, second]);
              final signedIn = ref.read(memberAccountProvider).signedIn;
              return ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 28 : 16,
                  vertical: wide ? 28 : 16,
                ),
                children: [
                  const _FeatureHero(
                    icon: Icons.favorite_outline,
                    eyebrow: 'MY DTM · PRIÈRE',
                    title: 'Confiez-nous votre prière',
                    subtitle:
                        'Un espace personnel pour partager votre demande avec l’église.',
                  ),
                  const SizedBox(height: 18),
                  if (!signedIn) ...[
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Text(
                          'Connectez-vous à My DTM pour envoyer votre demande de prière.',
                        ),
                      ),
                    ),
                    const MemberSignInCard(),
                  ] else if (_sent) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.check_circle_outline,
                              color: AppColors.success,
                              size: 52,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Votre demande a été reçue par le serveur. Merci de votre confiance.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.lock_outline,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Toutes les demandes restent privées. Seuls les responsables autorisés de l’église peuvent les consulter. Vous pouvez demander leur suppression à l’église.',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Form(
                      key: _form,
                      child: Card(
                        child: Padding(
                          padding: EdgeInsets.all(wide ? 26 : 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Votre demande',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Parlez-nous de votre sujet de prière.',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 24),
                              pair(
                                TextFormField(
                                  key: const Key('prayer-first-name'),
                                  controller: _firstName,
                                  maxLength: 60,
                                  decoration: const InputDecoration(
                                    labelText: 'Prénom *',
                                    prefixIcon: Icon(Icons.person_outline),
                                  ),
                                  validator: (v) => (v ?? '').trim().isEmpty
                                      ? 'Prénom obligatoire'
                                      : null,
                                ),
                                TextFormField(
                                  key: const Key('prayer-last-name'),
                                  controller: _lastName,
                                  maxLength: 60,
                                  decoration: const InputDecoration(
                                    labelText: 'Nom *',
                                    prefixIcon: Icon(Icons.badge_outlined),
                                  ),
                                  validator: (v) => (v ?? '').trim().isEmpty
                                      ? 'Nom obligatoire'
                                      : null,
                                ),
                              ),
                              pair(
                                TextFormField(
                                  key: const Key('prayer-phone'),
                                  controller: _phone,
                                  maxLength: 40,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'Téléphone / WhatsApp *',
                                    prefixIcon: Icon(Icons.phone_outlined),
                                  ),
                                  validator: (v) =>
                                      RegExp(
                                        r'^\+?[0-9 ()-]{6,40}$',
                                      ).hasMatch((v ?? '').trim())
                                      ? null
                                      : 'Numéro de téléphone invalide',
                                ),
                                TextFormField(
                                  controller: _email,
                                  maxLength: 255,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: const InputDecoration(
                                    labelText: 'E-mail (facultatif)',
                                    prefixIcon: Icon(Icons.mail_outline),
                                  ),
                                  validator: (v) =>
                                      v != null &&
                                          v.isNotEmpty &&
                                          !RegExp(
                                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                          ).hasMatch(v)
                                      ? 'Adresse e-mail invalide'
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                key: const Key('prayer-message'),
                                controller: _message,
                                minLines: 5,
                                maxLines: 10,
                                maxLength: 3000,
                                decoration: const InputDecoration(
                                  labelText: 'Sujet de prière *',
                                  alignLabelWithHint: true,
                                ),
                                validator: (v) => (v ?? '').trim().length < 10
                                    ? 'Écrivez au moins 10 caractères'
                                    : null,
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _details,
                                minLines: 2,
                                maxLines: 5,
                                maxLength: 2000,
                                decoration: const InputDecoration(
                                  labelText:
                                      'Détails complémentaires (facultatifs)',
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const Divider(height: 28),
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Je souhaite que ma demande reste confidentielle.',
                                ),
                                value: _confidential,
                                onChanged: (v) =>
                                    setState(() => _confidential = v ?? false),
                              ),
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Je souhaite être recontacté(e) au sujet de ma demande.',
                                ),
                                value: _recontact,
                                onChanged: (v) =>
                                    setState(() => _recontact = v ?? false),
                              ),
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                key: const Key('prayer-submit'),
                                onPressed: _sending ? null : _submit,
                                icon: const Icon(Icons.send_outlined),
                                label: Text(
                                  _sending
                                      ? 'Envoi en cours…'
                                      : 'Envoyer la demande',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class DonationScreen extends ConsumerWidget {
  const DonationScreen({super.key, required this.tenant});
  final int tenant;

  Future<void> _maintenance(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(
        Icons.construction_outlined,
        color: AppColors.premiumGold,
      ),
      title: const Text('Paiement en maintenance'),
      content: const Text(
        'Le paiement par Mobile Money sera bientôt disponible. Aucun paiement n’a été initié.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Compris'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text(
        _text(
          context,
          'Dons et offrandes',
          'Donations and offerings',
          'Пожертвования',
        ),
      ),
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: ref
          .read(clientFeaturesRepositoryProvider)
          .donationMethods(tenant),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Informations de versement indisponibles.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final methods = (snapshot.data!['methods'] as List? ?? []).cast<Map>();
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 700;
                return ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 28 : 16,
                    vertical: wide ? 28 : 16,
                  ),
                  children: [
                    _FeatureHero(
                      icon: Icons.volunteer_activism_outlined,
                      eyebrow: 'SMARTDTM · GÉNÉROSITÉ',
                      title: 'Dons et offrandes',
                      subtitle:
                          'Soutenez la mission de ${snapshot.data!['church_name'] ?? 'votre église'}.',
                    ),
                    const SizedBox(height: 22),
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(wide ? 26 : 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Donner par Mobile Money',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Le paiement intégré est en préparation. Le bouton ci-dessous affiche l’état du service ; aucune transaction ne sera créée.',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              key: const Key('donation-mobile-money'),
                              onPressed: () => _maintenance(context),
                              icon: const Icon(Icons.phone_android_outlined),
                              label: const Text('Payer par Mobile Money'),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              'Service en maintenance',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Autres moyens de donner',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (methods.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text(
                            'Aucune méthode de versement vérifiée n’a encore été publiée par l’église.',
                          ),
                        ),
                      ),
                    for (final method in methods)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.account_balance_outlined,
                                      color: AppColors.premiumGold,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '${method['label']}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Devise : ${method['currency']}',
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SelectableText('${method['instructions']}'),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    ),
  );
}
