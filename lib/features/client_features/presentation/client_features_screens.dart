import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_assets.dart';
import '../../replays/presentation/vod_playlists.dart';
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

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SizedBox(
          height:
              (MediaQuery.sizeOf(context).width < 600 ? 240.0 : 320.0) *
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
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: '${item['action_url'] ?? ''}'.isEmpty
                          ? null
                          : () => _action('${item['action_url']}'),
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
                            padding: const EdgeInsets.all(18),
                            child: AnimatedSwitcher(
                              duration: MediaQuery.disableAnimationsOf(context)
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
                                    style: TextStyle(
                                      color: image.isEmpty
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.onPrimaryContainer
                                          : Colors.white70,
                                    ),
                                  ),
                                  Text(
                                    '${item['title'] ?? ''}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          color: image.isEmpty
                                              ? Theme.of(
                                                  context,
                                                ).colorScheme.onPrimaryContainer
                                              : Colors.white,
                                          fontWeight: FontWeight.bold,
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
                                  if ('${item['action_url'] ?? ''}'.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Text(
                                        'Voir l’annonce  →',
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
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () => _manual(
                  (_index - 1 + widget.items.length) % widget.items.length,
                ),
                icon: const Icon(Icons.chevron_left),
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
                onPressed: () => _manual((_index + 1) % widget.items.length),
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Suivant',
              ),
            ],
          ),
      ],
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
        child: ListTile(
          leading: const Icon(Icons.church_outlined),
          title: Text(name),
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
      return AnnouncementCarousel(
        items: snapshot.data!,
        tenant: widget.tenant,
        active: widget.active,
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
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Image.asset(AppAssets.appIcon, width: 72, height: 72),
            ),
            const SizedBox(height: 12),
            Text(
              '${c['name'] ?? ''}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if ('${c['description'] ?? ''}'.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('${c['description']}'),
              ),
            if (c['logo'] is String && '${c['logo']}'.startsWith('https://'))
              SizedBox(
                height: 88,
                child: Image.network(
                  '${c['logo']}',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            if (address.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.place_outlined),
                title: Text(address),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Carte',
                      icon: const Icon(Icons.map_outlined),
                      onPressed: () => _launch(
                        context,
                        Uri.https('www.google.com', '/maps/search/', {
                          'api': '1',
                          'query': address,
                        }),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copier',
                      icon: const Icon(Icons.copy),
                      onPressed: () => _copy(context, address),
                    ),
                  ],
                ),
              ),
            if (phone.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.call_outlined),
                title: Text(phone),
                onTap: () => _launch(
                  context,
                  Uri(
                    scheme: 'tel',
                    path: phone.replaceAll(RegExp(r'[^+0-9]'), ''),
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Copier',
                  icon: const Icon(Icons.copy),
                  onPressed: () => _copy(context, phone),
                ),
              ),
            if (email.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.email_outlined),
                title: Text(email),
                onTap: () =>
                    _launch(context, Uri(scheme: 'mailto', path: email)),
              ),
            if ('${c['hours'] ?? ''}'.trim().isNotEmpty)
              ListTile(
                leading: const Icon(Icons.schedule),
                title: Text('${c['hours']}'),
              ),
            if (site.isNotEmpty && Uri.tryParse(site)?.scheme == 'https')
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(site),
                onTap: () => _launch(context, Uri.parse(site)),
              ),
            if (address.isEmpty &&
                phone.isEmpty &&
                email.isEmpty &&
                site.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'L’église n’a pas encore publié ses coordonnées.',
                  ),
                ),
              ),
          ],
        );
      },
    ),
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
          });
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
    body: _sent
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Votre demande a été reçue par le serveur. Merci de votre confiance.',
              ),
            ),
          )
        : Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Toutes les demandes restent privées. Seuls les responsables autorisés de l’église peuvent les consulter. Vous pouvez demander leur suppression à l’église.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('prayer-first-name'),
                  controller: _firstName,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: 'Prénom *'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Prénom obligatoire' : null,
                ),
                TextFormField(
                  key: const Key('prayer-last-name'),
                  controller: _lastName,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: 'Nom *'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Nom obligatoire' : null,
                ),
                TextFormField(
                  key: const Key('prayer-phone'),
                  controller: _phone,
                  maxLength: 40,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Téléphone / WhatsApp *',
                  ),
                  validator: (v) =>
                      RegExp(r'^\+?[0-9 ()-]{6,40}$').hasMatch((v ?? '').trim())
                      ? null
                      : 'Numéro de téléphone invalide',
                ),
                TextFormField(
                  controller: _email,
                  maxLength: 255,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail (facultatif)',
                  ),
                  validator: (v) =>
                      v != null &&
                          v.isNotEmpty &&
                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)
                      ? 'Adresse e-mail invalide'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('prayer-message'),
                  controller: _message,
                  minLines: 5,
                  maxLines: 10,
                  maxLength: 3000,
                  decoration: const InputDecoration(
                    labelText: 'Sujet de prière *',
                  ),
                  validator: (v) => (v ?? '').trim().length < 10
                      ? 'Écrivez au moins 10 caractères'
                      : null,
                ),
                TextFormField(
                  controller: _details,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 2000,
                  decoration: const InputDecoration(
                    labelText: 'Détails complémentaires (facultatifs)',
                  ),
                ),
                CheckboxListTile(
                  title: const Text(
                    'Je souhaite que ma demande reste confidentielle.',
                  ),
                  value: _confidential,
                  onChanged: (v) => setState(() => _confidential = v ?? false),
                ),
                CheckboxListTile(
                  title: const Text(
                    'Je souhaite être recontacté(e) au sujet de ma demande.',
                  ),
                  value: _recontact,
                  onChanged: (v) => setState(() => _recontact = v ?? false),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('prayer-submit'),
                  onPressed: _sending ? null : _submit,
                  child: Text(
                    _sending ? 'Envoi en cours…' : 'Envoyer la demande',
                  ),
                ),
              ],
            ),
          ),
  );
}

class DonationScreen extends ConsumerWidget {
  const DonationScreen({super.key, required this.tenant});
  final int tenant;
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
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Image.asset(AppAssets.appIcon, width: 72, height: 72),
            ),
            const SizedBox(height: 12),
            Text(
              '${snapshot.data!['church_name'] ?? 'Votre église'}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Les dons et les offrandes soutiennent la mission de l’église. Le paiement intégré n’est pas encore activé. Aucune transaction n’est créée dans l’application.',
            ),
            const SizedBox(height: 16),
            if (methods.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Aucune méthode de versement vérifiée n’a encore été publiée par l’église.',
                  ),
                ),
              ),
            for (final method in methods)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${method['label']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text('Devise : ${method['currency']}'),
                      SelectableText('${method['instructions']}'),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
