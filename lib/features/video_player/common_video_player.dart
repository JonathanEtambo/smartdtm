import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme/app_colors.dart';
import '../../core/config/app_config.dart';
import '../../l10n/app_localizations.dart';
import '../subtitles/data/ai_model_manager.dart';
import '../subtitles/data/on_device_ai_subtitle_engine.dart';
import '../subtitles/application/subtitle_controller.dart';
import '../subtitles/data/subtitle_api_client.dart';
import '../subtitles/data/subtitle_websocket_client.dart';
import '../subtitles/presentation/subtitle_overlay.dart';
import '../replays/domain/media_models.dart';
import 'live_playback_state.dart';
import 'fullscreen_video_page.dart';
import 'live_engagement_service.dart';

class CommonVideoPlayer extends StatefulWidget {
  const CommonVideoPlayer({
    super.key,
    required this.url,
    required this.purpose,
    this.onProgress,
    this.autoPlay,
    this.channelId,
    this.channelSlug,
    this.channelLanguage,
    this.httpHeaders = const {},
  });
  final String url;
  final MediaPurpose purpose;
  final ValueChanged<Duration>? onProgress;
  final bool? autoPlay;
  final int? channelId;
  final String? channelSlug;
  final String? channelLanguage;
  final Map<String, String> httpHeaders;
  @override
  State<CommonVideoPlayer> createState() => _CommonVideoPlayerState();
}

class _CommonVideoPlayerState extends State<CommonVideoPlayer>
    with WidgetsBindingObserver {
  final machine = LivePlaybackStateMachine();
  VideoPlayerController? controller;
  StreamSubscription<List<ConnectivityResult>>? _connectivity;
  Timer? _retryTimer;
  Timer? _viewerTimer;
  Timer? _captionTimer;
  LiveEngagementService? _engagement;
  ViewerSession? _viewer;
  List<CaptionLanguage> _languages = const [];
  String? _captionLanguage;
  final ValueNotifier<String?> _captionText = ValueNotifier(null);
  OnDeviceAiSubtitleEngine? _aiSubtitleEngine;
  StreamSubscription? _aiSubtitleSubscription;
  SubtitleController? _remoteSubtitles;
  SubtitleApiClient? _subtitleApi;
  String? _remoteChannel;
  int? _activeViewers;
  int _generation = 0;
  bool _disposed = false;
  bool get _autoPlay => widget.autoPlay ?? widget.purpose == MediaPurpose.live;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectivity = Connectivity().onConnectivityChanged.listen(
      _onConnectivity,
    );
    _open();
    unawaited(_restoreRemoteSubtitlePreference());
  }

  @override
  void didUpdateWidget(covariant CommonVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.purpose != widget.purpose) {
      machine.reset();
      _open();
      if (_captionLanguage?.startsWith('remote_') == true) {
        unawaited(_enableRemoteCaptions(_captionLanguage!.substring(7)));
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      controller?.pause();
      _captionTimer?.cancel();
      final viewer = _viewer;
      if (viewer != null) {
        _engagement?.heartbeat(
          viewer.token,
          widget.channelId!,
          'background',
          _captionLanguage,
        );
      }
    } else if (state == AppLifecycleState.resumed && _autoPlay) {
      controller?.play();
      if (_captionLanguage != null &&
          !_captionLanguage!.startsWith('remote_') &&
          _captionLanguage != 'ai_original') {
        _captionTimer?.cancel();
        _pollCaption();
        _captionTimer = Timer.periodic(
          const Duration(seconds: 3),
          (_) => _pollCaption(),
        );
      }
      _sendHeartbeat();
    }
  }

  Uri? _validatedUri() {
    final uri = Uri.tryParse(widget.url);
    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme)) {
      return null;
    }
    if (kReleaseMode && uri.scheme != 'https') return null;
    if (widget.purpose == MediaPurpose.live &&
        !uri.path.toLowerCase().endsWith('.m3u8')) {
      return null;
    }
    return uri;
  }

  Future<void> _open() async {
    final generation = ++_generation;
    _retryTimer?.cancel();
    final old = controller;
    controller = null;
    await old?.dispose();
    if (_disposed || generation != _generation) return;
    final uri = _validatedUri();
    machine.start();
    _log('environment player init: ${widget.purpose.name}; URL: ${widget.url}');
    _refresh();
    if (uri == null) {
      _fail('invalid HLS URI');
      return;
    }
    VideoPlayerController? next;
    try {
      next = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: widget.httpHeaders,
      );
      await next.initialize();
      if (_disposed || generation != _generation) {
        await next.dispose();
        return;
      }
      controller = next;
      next.addListener(_onVideoValue);
      if (_autoPlay) await next.play();
      machine.ready(playing: next.value.isPlaying);
      _log('player initialized');
      _refresh();
      if (widget.purpose == MediaPurpose.live &&
          widget.channelId != null &&
          widget.channelSlug != null) {
        await _startEngagement();
      }
    } catch (error) {
      await next?.dispose();
      if (!_disposed && generation == _generation) {
        _fail(error);
      }
    }
  }

  Future<void> _startEngagement() async {
    if (_viewer != null || _disposed) return;
    _engagement ??= LiveEngagementService();
    try {
      _languages = await _engagement!.languages(widget.channelSlug!);
      if (_disposed) return;
      _viewer = await _engagement!.join(widget.channelId!, widget.channelSlug!);
      _activeViewers = _viewer!.activeViewers;
      _viewerTimer?.cancel();
      _viewerTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _sendHeartbeat(),
      );
      _refresh();
    } catch (error) {
      _log('engagement unavailable: $error');
    }
  }

  Future<void> _sendHeartbeat() async {
    final viewer = _viewer;
    final c = controller;
    if (viewer == null || c == null || _disposed) return;
    final state = c.value.isBuffering
        ? 'buffering'
        : c.value.isPlaying
        ? 'playing'
        : 'paused';
    try {
      _activeViewers = await _engagement!.heartbeat(
        viewer.token,
        widget.channelId!,
        state,
        _captionLanguage,
      );
      _refresh();
    } catch (error) {
      _log('viewer heartbeat failed: $error');
    }
  }

  void _selectCaptions(String? language) {
    if (language?.startsWith('remote_') == true) {
      unawaited(_enableRemoteCaptions(language!.substring(7)));
      return;
    }
    unawaited(_stopRemoteCaptions());
    if (language == 'ai_original') {
      unawaited(_enableLocalAiCaptions());
      return;
    }
    unawaited(_stopLocalAiCaptions());
    _captionLanguage = language;
    _captionText.value = null;
    _captionTimer?.cancel();
    unawaited(_stopLocalAiCaptions());
    if (language != null) {
      _pollCaption();
      _captionTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => _pollCaption(),
      );
    }
    _refresh();
  }

  Future<void> _enableRemoteCaptions(String language) async {
    if (!AppConfig.useRemoteSubtitleEngine ||
        widget.purpose != MediaPurpose.live) {
      return;
    }
    await _stopLocalAiCaptions();
    try {
      final prefs = await SharedPreferences.getInstance();
      _remoteSubtitles ??= SubtitleController(
        SubtitleWebSocketClient(AppConfig.subtitleWsBaseUrl),
        prefs,
      )..addListener(_onRemoteSubtitleChanged);
      _subtitleApi ??= SubtitleApiClient(AppConfig.subtitleApiBaseUrl);
      final channel =
          widget.channelSlug ?? widget.channelId?.toString() ?? 'channel';
      final previousChannel = _remoteChannel;
      if (previousChannel != null && previousChannel != channel) {
        try {
          await _subtitleApi!.stop(previousChannel);
        } catch (error) {
          _log('previous subtitle worker stop failed: $error');
        }
      }
      final sourceLanguage = _remoteSourceLanguage(widget.channelLanguage);
      await _subtitleApi!.start(channel, widget.url, sourceLanguage);
      await _remoteSubtitles!.selectLanguage(language);
      await _remoteSubtitles!.connect(channel, widget.url);
      _remoteChannel = channel;
      _captionLanguage = 'remote_$language';
      _refresh();
    } catch (error) {
      _log('remote subtitles unavailable, legacy preserved: $error');
      _showCaptionMessage(
        'Moteur de sous-titres indisponible. La vidéo continue.',
      );
    }
  }

  String _remoteSourceLanguage(String? channelLanguage) {
    final raw = channelLanguage?.split(';').first.trim().toLowerCase();
    const aliases = {
      'fr': 'fr',
      'fra': 'fr',
      'fre': 'fr',
      'french': 'fr',
      'français': 'fr',
      'en': 'en',
      'eng': 'en',
      'english': 'en',
      'ru': 'ru',
      'rus': 'ru',
      'russian': 'ru',
      'russe': 'ru',
      'русский': 'ru',
    };
    return aliases[raw] ?? AppConfig.subtitleDefaultSourceLanguage;
  }

  Future<void> _restoreRemoteSubtitlePreference() async {
    if (!AppConfig.useRemoteSubtitleEngine ||
        widget.purpose != MediaPurpose.live) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final language = prefs.getString(SubtitleController.languageKey);
    if (language != null && {'fr', 'en', 'ru'}.contains(language)) {
      await _enableRemoteCaptions(language);
    }
  }

  void _onRemoteSubtitleChanged() {
    _captionText.value = _remoteSubtitles?.text;
    _refresh();
  }

  Future<void> _stopRemoteCaptions() async {
    final remote = _remoteSubtitles;
    if (remote == null) return;
    remote.removeListener(_onRemoteSubtitleChanged);
    remote.dispose();
    _remoteSubtitles = null;
    _remoteChannel = null;
  }

  Future<void> _enableLocalAiCaptions() async {
    final source =
        widget.channelLanguage?.split(';').first.toLowerCase() ?? 'fr';
    if (!{'ln', 'fr', 'en', 'ru'}.contains(source)) {
      _showCaptionMessage(
        'Sous-titres intelligents non encore disponibles pour cette langue.',
      );
      return;
    }
    final manager = AiModelManager();
    if (!await manager.isInstalled()) {
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sous-titres intelligents SmartDTM'),
          content: const Text(
            'Pour activer les sous-titres intelligents CHBP, un module linguistique doit être téléchargé.\n\n'
            'Taille : 348,5 Mo\nConnexion : Wi-Fi ou données mobiles\nVérification : SHA-256.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Télécharger'),
            ),
          ],
        ),
      );
      if (accepted != true) {
        await manager.dispose();
        return;
      }
      _showCaptionMessage('Téléchargement du module linguistique…');
      try {
        await manager.download();
      } catch (error) {
        await manager.dispose();
        _showCaptionMessage('Téléchargement impossible : $error');
        return;
      }
    }
    await _stopLocalAiCaptions();
    final engine = OnDeviceAiSubtitleEngine(
      channelId:
          widget.channelId?.toString() ?? widget.channelSlug ?? widget.url,
      hlsUrl: widget.url,
      sourceLanguage: source,
      headers: widget.httpHeaders,
      modelManager: manager,
    );
    _aiSubtitleEngine = engine;
    _captionLanguage = 'ai_original';
    _aiSubtitleSubscription = engine.segments.listen((segment) {
      if (!_disposed) {
        _captionText.value = segment.text;
        _refresh();
      }
    });
    try {
      await engine.start(targetLanguage: source);
    } catch (_) {
      await _stopLocalAiCaptions();
      _showCaptionMessage(
        'Sous-titres intelligents indisponibles sur cet appareil.',
      );
    }
  }

  void _showCaptionMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _stopLocalAiCaptions() async {
    await _aiSubtitleSubscription?.cancel();
    _aiSubtitleSubscription = null;
    await _aiSubtitleEngine?.dispose();
    _aiSubtitleEngine = null;
  }

  Future<void> _pollCaption() async {
    final language = _captionLanguage;
    if (language == null ||
        language.startsWith('remote_') ||
        language == 'ai_original' ||
        _engagement == null ||
        widget.channelSlug == null ||
        _disposed) {
      return;
    }
    try {
      final cue = await _engagement!.cue(widget.channelSlug!, language);
      if (!_disposed && language == _captionLanguage) {
        _captionText.value = cue?.text;
        _refresh();
      }
    } catch (error) {
      _log('caption polling failed: $error');
    }
  }

  void _fail(Object error) {
    _log('initialization error: $error');
    final delay = machine.failed();
    _refresh();
    if (delay != null) {
      _log(
        'retry ${machine.retryCount}/${machine.maximumRetryCount} in ${delay.inSeconds}s',
      );
      _retryTimer = Timer(delay, _open);
    }
  }

  void _onVideoValue() {
    final c = controller;
    if (c == null || _disposed) return;
    widget.onProgress?.call(c.value.position);
    final next = c.value.isBuffering
        ? MediaPlayerStatus.buffering
        : c.value.isPlaying
        ? MediaPlayerStatus.playing
        : MediaPlayerStatus.paused;
    if (machine.status != next) {
      machine.status = next;
      _log('state: ${next.name}');
      _refresh();
    }
  }

  void _onConnectivity(List<ConnectivityResult> results) {
    final offline =
        results.isEmpty || results.every((e) => e == ConnectivityResult.none);
    if (offline) {
      _retryTimer?.cancel();
      machine.offline();
      controller?.pause();
      _refresh();
    } else if (machine.status == MediaPlayerStatus.offline) {
      machine.reset();
      _open();
    }
  }

  void _manualRetry() {
    machine.reset();
    _open();
  }

  Future<void> _openFullscreen() async {
    final activeController = controller;
    if (activeController == null || !activeController.value.isInitialized) {
      return;
    }
    _log(
      'fullscreen opened with controller ${identityHashCode(activeController)}',
    );
    await Navigator.of(context).push<void>(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, animation, _) => FadeTransition(
          opacity: animation,
          child: FullscreenVideoPage(
            controller: activeController,
            purpose: widget.purpose,
            captionText: _captionText,
          ),
        ),
      ),
    );
    _log(
      'fullscreen closed with controller ${identityHashCode(activeController)}',
    );
  }

  void _refresh() {
    if (mounted && !_disposed) setState(() {});
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('CHBP live: $message');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposed = true;
    _generation++;
    _retryTimer?.cancel();
    _viewerTimer?.cancel();
    _captionTimer?.cancel();
    final viewer = _viewer;
    if (viewer != null) _engagement?.leave(viewer.token);
    _engagement?.close();
    final remote = _remoteSubtitles;
    if (remote != null) {
      remote.removeListener(_onRemoteSubtitleChanged);
      remote.dispose();
    }
    _subtitleApi?.close();
    _captionText.dispose();
    _connectivity?.cancel();
    controller?.removeListener(_onVideoValue);
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    Widget content;
    if (machine.status == MediaPlayerStatus.error) {
      content = _ErrorState(onRetry: _manualRetry);
    } else if (machine.status == MediaPlayerStatus.offline) {
      content = _ErrorState(onRetry: _manualRetry, offline: true);
    } else if (c == null || !c.value.isInitialized) {
      content = _LoadingState(
        retrying: machine.status == MediaPlayerStatus.retrying,
      );
    } else {
      content = Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: c.value.aspectRatio,
              child: VideoPlayer(c),
            ),
          ),
          if (widget.purpose != MediaPurpose.live)
            Align(
              alignment: Alignment.bottomCenter,
              child: VideoProgressIndicator(
                c,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: AppColors.electricCyan,
                ),
              ),
            ),
          if (machine.status == MediaPlayerStatus.buffering)
            const Center(child: CircularProgressIndicator()),
          Center(
            child: IconButton.filled(
              tooltip: c.value.isPlaying
                  ? AppLocalizations.of(context).pause
                  : AppLocalizations.of(context).play,
              onPressed: () => c.value.isPlaying ? c.pause() : c.play(),
              icon: Icon(c.value.isPlaying ? Icons.pause : Icons.play_arrow),
            ),
          ),
          if (widget.purpose == MediaPurpose.live)
            Positioned(
              left: 12,
              top: 12,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.liveRed,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(
                    AppLocalizations.of(context).live,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          if (_activeViewers != null)
            Positioned(
              right: 12,
              top: 12,
              child: _ViewerBadge(count: _activeViewers!),
            ),
          if (_captionText.value != null)
            Positioned(
              left: 20,
              right: 20,
              bottom: 52,
              child: ValueListenableBuilder<String?>(
                valueListenable: _captionText,
                builder: (_, text, __) => text == null
                    ? const SizedBox.shrink()
                    : SubtitleOverlay(text: text),
              ),
            ),
          if (widget.purpose == MediaPurpose.live)
            Positioned(
              left: 8,
              bottom: 8,
              child: PopupMenuButton<String>(
                tooltip: 'Sous-titres',
                initialValue: _captionLanguage ?? 'off',
                onSelected: (value) =>
                    _selectCaptions(value == 'off' ? null : value),
                itemBuilder: (_) => _languages.isEmpty
                    ? [
                        const PopupMenuItem<String>(
                          value: 'off',
                          child: Text('Désactivés'),
                        ),
                        if (AppConfig.useRemoteSubtitleEngine) ...const [
                          PopupMenuItem(
                            value: 'remote_fr',
                            child: Text('Français · moteur distant'),
                          ),
                          PopupMenuItem(
                            value: 'remote_en',
                            child: Text('English · remote engine'),
                          ),
                          PopupMenuItem(
                            value: 'remote_ru',
                            child: Text('Русский · удалённый движок'),
                          ),
                        ],
                        if (AppConfig.enableAiSubtitles)
                          const PopupMenuItem<String>(
                            value: 'ai_original',
                            child: Text('Original · IA locale'),
                          ),
                      ]
                    : [
                        const PopupMenuItem(
                          value: 'off',
                          child: Text('Désactivés'),
                        ),
                        if (AppConfig.useRemoteSubtitleEngine) ...const [
                          PopupMenuItem(
                            value: 'remote_fr',
                            child: Text('Français · moteur distant'),
                          ),
                          PopupMenuItem(
                            value: 'remote_en',
                            child: Text('English · remote engine'),
                          ),
                          PopupMenuItem(
                            value: 'remote_ru',
                            child: Text('Русский · удалённый движок'),
                          ),
                        ],
                        if (AppConfig.enableAiSubtitles)
                          const PopupMenuItem<String>(
                            value: 'ai_original',
                            child: Text('Original · IA locale'),
                          ),
                        ..._languages.map(
                          (language) => PopupMenuItem(
                            value: language.code,
                            child: Text(language.label),
                          ),
                        ),
                      ],
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.closed_caption, color: Colors.white),
                ),
              ),
            ),
          Positioned(
            right: 8,
            bottom: 8,
            child: IconButton.filledTonal(
              key: const Key('fullscreen-button'),
              tooltip: AppLocalizations.of(context).fullscreen,
              onPressed: _openFullscreen,
              icon: const Icon(Icons.fullscreen_rounded),
            ),
          ),
        ],
      );
    }
    return AspectRatio(
      key: const Key('video-aspect-ratio'),
      aspectRatio: 16 / 9,
      child: ColoredBox(color: AppColors.deepNavy, child: content),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState({required this.retrying});
  final bool retrying;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        if (retrying) ...[
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context).retrying,
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ],
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry, this.offline = false});
  final VoidCallback onRetry;
  final bool offline;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.wifi_off : Icons.live_tv_outlined,
              color: Colors.white,
              size: 34,
            ),
            const SizedBox(height: 10),
            Text(
              offline ? t.noInternet : t.liveStreamError,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t.liveWifiHint,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(t.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewerBadge extends StatelessWidget {
  const _ViewerBadge({required this.count});
  final int count;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.visibility, color: Colors.white, size: 16),
          const SizedBox(width: 5),
          Text(
            '$count',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}
