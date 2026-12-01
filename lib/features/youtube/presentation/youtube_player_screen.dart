import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' as inapp;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import '../../../core/storage/preferences.dart';
import '../../../core/config/environment.dart';
import '../../../core/constants/app_assets.dart';
import '../../replays/data/media_view_tracker.dart';
import '../../../app/theme/app_colors.dart';
import '../data/youtube_repository.dart';
import '../../bible/presentation/bible_screen.dart';
import '../../bible/presentation/notes_screen.dart';
import '../../bible/data/local_bible_store.dart';

/// Official IFrame API inside the maintained Flutter WebView. No stream extraction.
class YoutubePlayerScreen extends ConsumerStatefulWidget {
  const YoutubePlayerScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<YoutubePlayerScreen> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<YoutubePlayerScreen>
    with WidgetsBindingObserver {
  late Future<Map<String, dynamic>> _video;
  WebViewController? _controller;
  inapp.InAppWebViewController? _windowsController;
  inapp.WebViewEnvironment? _windowsEnvironment;
  String? _windowsHtml;
  GlobalKey _windowsPlayerKey = GlobalKey();
  Timer? _readyTimeout;
  bool _fullscreen = false, _failed = false, _ready = false, _starting = false;
  int? _playerErrorCode;
  bool _autoplayBlocked = false;
  bool _ended = false;
  bool _viewRecorded = false;
  int? _viewCount;
  String get _playerOrigin {
    const override = String.fromEnvironment('SMARTDTM_PLAYER_ORIGIN');
    if (override.isNotEmpty) return override;
    final api = ApiConfig.forEnvironment(activeEnvironment).baseUrl;
    return api.isEmpty ? 'https://smartdtm.invalid' : Uri.parse(api).origin;
  }

  double _lastSaved = -10;
  bool _resumeAllowed = false;
  bool _companionOpen = false;
  int _companionTab = 0;
  List<BibleVerse> _pendingVerses = const [];
  int _pendingVerseGeneration = 0;

  Widget _companion() => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: TextButton.icon(
              onPressed: () => setState(() => _companionTab = 0),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Bible'),
            ),
          ),
          Expanded(
            child: TextButton.icon(
              onPressed: () => setState(() => _companionTab = 1),
              icon: const Icon(Icons.edit_note),
              label: const Text('Notes'),
            ),
          ),
          IconButton(
            tooltip: 'Fermer le panneau',
            onPressed: () => setState(() => _companionOpen = false),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      Expanded(
        child: IndexedStack(
          index: _companionTab,
          children: [
            BibleScreen(
              embedded: true,
              onOpenNotes: () => setState(() => _companionTab = 1),
              onAddToNote: (verses) => setState(() {
                _pendingVerses = verses;
                _pendingVerseGeneration++;
                _companionTab = 1;
              }),
            ),
            NotesScreen(
              key: ValueKey(_pendingVerseGeneration),
              embedded: true,
              videoId: widget.id,
              verses: _pendingVerses,
            ),
          ],
        ),
      ),
    ],
  );

  bool get _supported =>
      !kIsWeb &&
      [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ].contains(defaultTargetPlatform);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _video = ref.read(youtubeRepositoryProvider).video(widget.id);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _command('if(player && player.pauseVideo) player.pauseVideo();');
    }
  }

  Future<void> _command(String javascript) async {
    try {
      await _controller?.runJavaScript(javascript);
      await _windowsController?.evaluateJavascript(source: javascript);
    } catch (_) {
      /* A disposed/unready WebView cannot receive commands. */
    }
  }

  void _handleMessage(String message, String id) {
    if (!mounted) return;
    try {
      final data = jsonDecode(message) as Map<String, dynamic>;
      if (data['event'] == 'position' && !_viewRecorded && data['seconds'] is num && (data['seconds'] as num) > 0) {
        _viewRecorded = true;
        unawaited(_video.then((video) async {
          if (video['broadcast_type'] == 'live') {
            final count = await MediaViewTracker.record(kind: 'live', id: widget.id);
            if (mounted && count != null) setState(() => _viewCount = count);
          }
        }).catchError((Object _) {}));
      }
      if (data['event'] == 'ready') {
        _readyTimeout?.cancel();
        setState(() => _ready = true);
      } else if (data['event'] == 'autoplay_blocked') {
        setState(() => _autoplayBlocked = true);
      } else if (data['event'] == 'error') {
        _readyTimeout?.cancel();
        setState(() {
          _playerErrorCode = (data['seconds'] as num?)?.toInt();
          _failed = true;
        });
      } else if (data['event'] == 'position' &&
          _resumeAllowed &&
          data['seconds'] is num) {
        final seconds = (data['seconds'] as num).toDouble();
        if (seconds.isFinite &&
            seconds >= 0 &&
            (seconds - _lastSaved).abs() >= 5) {
          _lastSaved = seconds;
          unawaited(
            ref
                .read(sharedPreferencesProvider)
                .setDouble('smartdtm.youtube.position.$id', seconds),
          );
        }
      } else if (data['event'] == 'ended') {
        setState(() => _ended = true);
        unawaited(
          ref
              .read(sharedPreferencesProvider)
              .remove('smartdtm.youtube.position.$id'),
        );
      }
    } catch (_) {
      // Ignore malformed bridge messages; never evaluate received code.
    }
  }

  Future<void> _startWindows(Map<String, dynamic> video) async {
    if (video['broadcast_type'] == 'live') {
      _accountRequired();
      return;
    }
    if (_starting || _windowsHtml != null) return;
    final id = '${video['youtube_video_id']}';
    if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) {
      setState(() => _failed = true);
      return;
    }
    setState(() {
      _starting = true;
      _failed = false;
      _playerErrorCode = null;
      _autoplayBlocked = false;
    });
    _resumeAllowed = ['video', 'completed'].contains(video['broadcast_type']);
    final position = _resumeAllowed
        ? ref
                  .read(sharedPreferencesProvider)
                  .getDouble('smartdtm.youtube.position.$id') ??
              0
        : 0.0;
    try {
      var environment = _windowsEnvironment;
      if (environment == null) {
        final version = await inapp.WebViewEnvironment.getAvailableVersion();
        if (version == null) throw StateError('WebView2 Runtime absent');
        final directory = await getApplicationSupportDirectory();
        environment = await inapp.WebViewEnvironment.create(
          settings: inapp.WebViewEnvironmentSettings(
            userDataFolder: '${directory.path}\\smartdtm_webview2',
          ),
        );
      }
      if (!mounted) {
        await environment.dispose();
        return;
      }
      final origin = _playerOrigin;
      setState(() {
        _windowsEnvironment = environment;
        _windowsHtml = youtubeEmbedHtml(id, origin, position);
        _starting = false;
      });
      _readyTimeout = Timer(const Duration(seconds: 25), () {
        if (mounted && !_ready) setState(() => _failed = true);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _starting = false;
        });
      }
    }
  }

  Widget _windowsPlayer(Map<String, dynamic> video) => inapp.InAppWebView(
    key: _windowsPlayerKey,
    webViewEnvironment: _windowsEnvironment,
    initialData: inapp.InAppWebViewInitialData(
      data: _windowsHtml!,
      baseUrl: inapp.WebUri(_playerOrigin),
    ),
    initialSettings: inapp.InAppWebViewSettings(
      javaScriptEnabled: true,
      mediaPlaybackRequiresUserGesture: false,
      useShouldOverrideUrlLoading: true,
    ),
    onWebViewCreated: (controller) {
      _windowsController = controller;
      controller.addJavaScriptHandler(
        handlerName: 'SmartDtmPlayer',
        callback: (arguments) {
          if (arguments.isNotEmpty && arguments.first is String) {
            _handleMessage(
              arguments.first as String,
              '${video['youtube_video_id']}',
            );
          }
          return null;
        },
      );
    },
    shouldOverrideUrlLoading: (controller, action) async {
      if (!action.isForMainFrame) return inapp.NavigationActionPolicy.ALLOW;
      final uri = Uri.tryParse(action.request.url?.toString() ?? '');
      if (uri == null ||
          uri.toString() == 'about:blank' ||
          (uri.scheme == 'https' &&
              uri.host == Uri.parse(_playerOrigin).host)) {
        return inapp.NavigationActionPolicy.ALLOW;
      }
      if (uri.scheme == 'https' &&
          (uri.host == 'youtube.com' ||
              uri.host.endsWith('.youtube.com') ||
              uri.host == 'youtu.be' ||
              uri.host == 'accounts.google.com')) {
        unawaited(
          launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          ).catchError((_) => false),
        );
      }
      return inapp.NavigationActionPolicy.CANCEL;
    },
    onReceivedError: (controller, request, error) {
      if (mounted && request.isForMainFrame == true) {
        setState(() => _failed = true);
      }
    },
  );

  Future<void> _start(Map<String, dynamic> video) async {
    if (video['broadcast_type'] == 'live') {
      _accountRequired();
      return;
    }
    if (_starting || _controller != null) return;
    final id = '${video['youtube_video_id']}';
    if (!RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id)) {
      setState(() => _failed = true);
      return;
    }
    setState(() {
      _starting = true;
      _failed = false;
      _playerErrorCode = null;
      _autoplayBlocked = false;
    });
    _resumeAllowed = ['video', 'completed'].contains(video['broadcast_type']);
    final preferences = ref.read(sharedPreferencesProvider);
    final position = _resumeAllowed
        ? preferences.getDouble('smartdtm.youtube.position.$id') ?? 0
        : 0.0;
    // The served HTTPS origin identifies this application's YouTube player.
    final origin = _playerOrigin;
    try {
      final PlatformWebViewControllerCreationParams parameters =
          WebViewPlatform.instance is WebKitWebViewPlatform
          ? WebKitWebViewControllerCreationParams(
              allowsInlineMediaPlayback: true,
              mediaTypesRequiringUserAction: const {
                PlaybackMediaTypes.audio,
                PlaybackMediaTypes.video,
              },
            )
          : const PlatformWebViewControllerCreationParams();
      final controller =
          WebViewController.fromPlatformCreationParams(parameters)
            ..setJavaScriptMode(JavaScriptMode.unrestricted)
            ..setBackgroundColor(Colors.black);
      if (controller.platform is AndroidWebViewController) {
        await (controller.platform as AndroidWebViewController)
            .setMediaPlaybackRequiresUserGesture(false);
      }
      await controller.addJavaScriptChannel(
        'SmartDtmPlayer',
        onMessageReceived: (message) => _handleMessage(message.message, id),
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (!request.isMainFrame) return NavigationDecision.navigate;
            final uri = Uri.tryParse(request.url);
            if (request.url == 'about:blank' ||
                (uri?.scheme == 'https' &&
                    uri?.host == Uri.parse(origin).host)) {
              return NavigationDecision.navigate;
            }
            // Preserve official player links without navigating the app's WebView away.
            if (uri != null &&
                uri.scheme == 'https' &&
                (uri.host == 'youtube.com' ||
                    uri.host.endsWith('.youtube.com') ||
                    uri.host == 'youtu.be' ||
                    uri.host == 'accounts.google.com')) {
              unawaited(
                launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                ).catchError((_) => false),
              );
            }
            return NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            if (mounted && error.isForMainFrame == true) {
              setState(() => _failed = true);
            }
          },
        ),
      );
      await controller.loadHtmlString(
        youtubeEmbedHtml(id, origin, position),
        baseUrl: origin,
      );
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _starting = false;
      });
      _readyTimeout = Timer(const Duration(seconds: 25), () {
        if (mounted && !_ready) setState(() => _failed = true);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _starting = false;
        });
      }
    }
  }

  Future<void> _retry(Map<String, dynamic> video) async {
    await _command('if(player && player.destroy) player.destroy();');
    _readyTimeout?.cancel();
    if (!mounted) return;
    setState(() {
      _controller = null;
      _windowsController = null;
      _windowsHtml = null;
      _windowsPlayerKey = GlobalKey();
      _ready = false;
      _failed = false;
      _starting = false;
      _ended = false;
    });
    if (defaultTargetPlatform == TargetPlatform.windows && !kIsWeb) {
      await _startWindows(video);
    } else {
      await _start(video);
    }
  }

  Widget _poster(Map<String, dynamic> video) => ColoredBox(
    color: AppColors.deepNavy,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(AppAssets.appIcon, fit: BoxFit.contain),
        if ('${video['thumbnail_url'] ?? ''}'.startsWith('https://'))
          Image.network(
            '${video['thumbnail_url']}',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        Center(
          child: FilledButton.icon(
            onPressed: _supported
                ? () => defaultTargetPlatform == TargetPlatform.windows
                      ? _startWindows(video)
                      : _start(video)
                : () => _external(video),
            icon: Icon(
              _supported ? Icons.play_arrow_rounded : Icons.open_in_new,
            ),
            label: Text(_supported ? 'Lire la vidéo' : 'Ouvrir dans YouTube'),
          ),
        ),
      ],
    ),
  );

  String _errorText() => switch (_playerErrorCode) {
    2 => 'Identifiant vidéo invalide.',
    5 => 'Le lecteur YouTube a rencontré une erreur.',
    100 => 'Cette vidéo a été supprimée ou rendue privée.',
    101 || 150 => 'Cette vidéo interdit la lecture intégrée.',
    153 => 'YouTube ne reconnaît pas l’origine du lecteur.',
    _ => 'La lecture n’a pas pu démarrer.',
  };

  Future<void> _external(Map<String, dynamic> video) async {
    if (video['broadcast_type'] == 'live') {
      _accountRequired();
      return;
    }
    final id = '${video['youtube_video_id']}';
    if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) return;
    try {
      final opened = await launchUrl(
        Uri.https('www.youtube.com', '/watch', {'v': id}),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw StateError('No handler');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible d’ouvrir YouTube sur cet appareil.'),
          ),
        );
      }
    }
  }

  void _accountRequired() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Connexion requise'),
        content: const Text(
          'Connectez-vous pour profiter de cette fonctionnalité. '
          'Le service de compte SmartDTM doit encore être configuré.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Retour'),
          ),
        ],
      ),
    );
  }

  void _replay() {
    setState(() => _ended = false);
    _command(
      'if(player && player.seekTo) { player.seekTo(0, true); player.playVideo(); }',
    );
  }

  Future<void> _setFullscreen(bool value) async {
    setState(() => _fullscreen = value);
    await SystemChrome.setEnabledSystemUIMode(
      value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    await SystemChrome.setPreferredOrientations(
      value
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : DeviceOrientation.values,
    );
  }

  @override
  void dispose() {
    _readyTimeout?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_command('if(player && player.destroy) player.destroy();'));
    unawaited(_windowsEnvironment?.dispose() ?? Future<void>.value());
    if (_fullscreen) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      unawaited(
        SystemChrome.setPreferredOrientations(DeviceOrientation.values),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_fullscreen,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && _fullscreen) _setFullscreen(false);
    },
    child: Scaffold(
      appBar: _fullscreen ? null : AppBar(title: const Text('Lecture vidéo')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _video,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Cette vidéo est indisponible.'),
                  TextButton(
                    onPressed: () => setState(() {
                      _video = ref
                          .read(youtubeRepositoryProvider)
                          .video(widget.id);
                    }),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final video = snapshot.data!;
          final allowed =
              video['is_embeddable'] == true &&
              video['broadcast_type'] != 'unavailable';
          final published = DateTime.tryParse('${video['published_at'] ?? ''}');
          final player = _windowsHtml != null
              ? _windowsPlayer(video)
              : _controller != null
              ? WebViewWidget(controller: _controller!)
              : const SizedBox.shrink();
          if (_fullscreen) {
            return SafeArea(
              child: Column(
                children: [
                  Expanded(child: player),
                  TextButton.icon(
                    onPressed: () => _setFullscreen(false),
                    icon: const Icon(Icons.fullscreen_exit),
                    label: const Text('Quitter le plein écran'),
                  ),
                ],
              ),
            );
          }
          final videoContent = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    '${video['title'] ?? ''}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (video['broadcast_type'] == 'live' || (int.tryParse('${video['smartdtm_view_count'] ?? 0}') ?? 0) > 0) Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('${_viewCount ?? video['smartdtm_view_count'] ?? 0} vues du direct dans SmartDTM',
                      style: Theme.of(context).textTheme.bodySmall),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 200),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: !allowed
                            ? const ColoredBox(
                                color: AppColors.deepNavy,
                                child: Center(
                                  child: Text(
                                    'Lecture intégrée indisponible',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              )
                            : _failed
                            ? ColoredBox(
                                color: AppColors.deepNavy,
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.error_outline,
                                          color: Colors.white,
                                          size: 40,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _errorText(),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        FilledButton(
                                          onPressed: () => _retry(video),
                                          child: const Text('Réessayer'),
                                        ),
                                        if (_playerErrorCode == 101 ||
                                            _playerErrorCode == 150 ||
                                            _playerErrorCode == 100)
                                          TextButton(
                                            onPressed: () => _external(video),
                                            child: const Text(
                                              'Ouvrir dans YouTube',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : _controller != null || _windowsHtml != null
                            ? player
                            : _starting
                            ? const ColoredBox(
                                color: AppColors.deepNavy,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            : _poster(video),
                      ),
                    ),
                  ),
                  if (_autoplayBlocked && !_failed)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Touchez Lire dans le lecteur pour démarrer la vidéo.',
                      ),
                    ),
                  if ((_controller != null || _windowsHtml != null) && !_failed)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _setFullscreen(true),
                        icon: const Icon(Icons.fullscreen),
                        label: const Text('Plein écran'),
                      ),
                    ),
                  if (_ended)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: _replay,
                        icon: const Icon(Icons.replay),
                        label: const Text('Relire la vidéo'),
                      ),
                    ),
                  const SizedBox(height: 20),
                  if (video['broadcast_type'] == 'live')
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(label: Text('EN DIRECT')),
                    ),
                  if (published != null)
                    Text(
                      'Publié le : ${DateFormat('dd/MM/yyyy').format(published.toLocal())}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.download_outlined),
                        label: const Text('Télécharger'),
                      ),
                      TextButton.icon(
                        onPressed: _accountRequired,
                        icon: const Icon(Icons.favorite_border),
                        label: const Text('Favori'),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          final id = '${video['youtube_video_id'] ?? ''}';
                          if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) {
                            SharePlus.instance.share(
                              ShareParams(
                                text: 'https://www.youtube.com/watch?v=$id',
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Partager'),
                      ),
                      if (_controller != null || _windowsHtml != null) ...[
                        TextButton.icon(
                          onPressed: () => setState(() {
                            _companionOpen = true;
                            _companionTab = 0;
                          }),
                          icon: const Icon(Icons.menu_book_outlined),
                          label: const Text('Bible'),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() {
                            _companionOpen = true;
                            _companionTab = 1;
                          }),
                          icon: const Icon(Icons.edit_note),
                          label: const Text('Notes'),
                        ),
                      ],
                    ],
                  ),
                  if (!allowed) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Cette vidéo ne peut pas être intégrée dans l’application.',
                    ),
                    TextButton.icon(
                      onPressed: () => _external(video),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Ouvrir dans YouTube'),
                    ),
                  ],
                ],
              ),
            ),
          );
          return LayoutBuilder(
            builder: (context, limits) {
              if (limits.maxWidth >= 900) {
                return Row(
                  children: [
                    Expanded(child: videoContent),
                    if (_companionOpen) ...[
                      const VerticalDivider(width: 1),
                      SizedBox(
                        width: (limits.maxWidth * .42)
                            .clamp(360, 600)
                            .toDouble(),
                        child: _companion(),
                      ),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  Expanded(flex: 2, child: videoContent),
                  if (_companionOpen) ...[
                    const Divider(height: 1),
                    Expanded(flex: 3, child: _companion()),
                  ],
                ],
              );
            },
          );
        },
      ),
    ),
  );
}

/// Fixed official origin for the player; application origin identifies the embedding client.
String youtubeEmbedHtml(String videoId, String origin, double start) {
  if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId)) {
    throw const FormatException('Invalid video ID');
  }
  final options = jsonEncode({
    'videoId': videoId,
    'host': 'https://www.youtube.com',
    'width': '100%',
    'height': '100%',
    'playerVars': {
      'origin': origin,
      'widget_referrer': origin,
      'playsinline': 1,
      'controls': 1,
      'autoplay': 0,
      'start': start.isFinite && start > 0 ? start.floor() : 0,
    },
  });
  return '''<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="referrer" content="strict-origin-when-cross-origin"><style>html,body,#player{margin:0;width:100%;height:100%;background:black}</style></head><body><div id="player"></div><script>
var player; var timer;
function send(event, seconds) {
 var message=JSON.stringify({event:event,seconds:seconds});
 if(window.SmartDtmPlayer) window.SmartDtmPlayer.postMessage(message);
 else if(window.flutter_inappwebview) window.flutter_inappwebview.callHandler('SmartDtmPlayer',message);
}
function onYouTubeIframeAPIReady() {
 var options=$options;
 options.events={onReady:function(){send('ready');player.playVideo();},onAutoplayBlocked:function(){send('autoplay_blocked');},onError:function(e){send('error',e.data);},onStateChange:function(e){
 clearInterval(timer); if(e.data===1) timer=setInterval(function(){send('position',player.getCurrentTime());},5000);
 if(e.data===0) send('ended');
 }};
 player=new YT.Player('player',options);
}
</script><script src="https://www.youtube.com/iframe_api"></script></body></html>''';
}
