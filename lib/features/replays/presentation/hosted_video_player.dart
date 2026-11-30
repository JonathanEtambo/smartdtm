import 'dart:async';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// A single-file MP4/HLS player. It never opens a playlist or another video.
class HostedVideoPlayer extends StatefulWidget {
  const HostedVideoPlayer({
    super.key,
    required this.url,
    this.autoplay = false,
    this.onProgress,
    this.onStarted,
    this.authorizationToken,
  });
  final String url;
  final bool autoplay;
  final ValueChanged<Duration>? onProgress;
  final VoidCallback? onStarted;
  final String? authorizationToken;

  @override
  State<HostedVideoPlayer> createState() => _HostedVideoPlayerState();
}

class _HostedVideoPlayerState extends State<HostedVideoPlayer> {
  late final Player _player;
  late final VideoController _controller;
  final _videoKey = GlobalKey<VideoState>();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false, _ended = false, _started = false;
  double _volume = 100;
  String? _error;

  @override
  void initState() {
    super.initState();
    MediaKit.ensureInitialized();
    _player = Player();
    _controller = VideoController(_player);
    _subscriptions.add(
      _player.stream.position.listen((value) {
        if (!mounted) return;
        setState(() => _position = value);
        widget.onProgress?.call(value);
      }),
    );
    _subscriptions.add(
      _player.stream.duration.listen((value) {
        if (mounted) setState(() => _duration = value);
      }),
    );
    _subscriptions.add(
      _player.stream.playing.listen((value) {
        if (!mounted) return;
        if (value && !_started) {
          _started = true;
          widget.onStarted?.call();
        }
        setState(() => _playing = value);
      }),
    );
    _subscriptions.add(
      _player.stream.completed.listen((value) {
        if (mounted && value) setState(() => _ended = true);
      }),
    );
    _subscriptions.add(
      _player.stream.error.listen((value) {
        if (mounted) setState(() => _error = value);
      }),
    );
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      await _player.setPlaylistMode(PlaylistMode.none);
      await _player.open(Media(widget.url, httpHeaders: widget.authorizationToken == null
          ? null : {'Authorization': 'Bearer ${widget.authorizationToken}'}), play: widget.autoplay);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _replay() async {
    await _player.seek(Duration.zero);
    if (mounted) setState(() => _ended = false);
    await _player.play();
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Video(key: _videoKey, controller: _controller),
            if (_ended)
              ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: FilledButton.icon(
                    onPressed: _replay,
                    icon: const Icon(Icons.replay),
                    label: const Text('Relire la vidéo'),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text('Lecture impossible : $_error',
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      Slider(
        value: _duration.inMilliseconds <= 0
            ? 0
            : (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0),
        onChanged: _duration.inMilliseconds <= 0
            ? null
            : (value) => _player.seek(Duration(
                milliseconds: (_duration.inMilliseconds * value).round())),
      ),
      Row(
        children: [
          IconButton(
            tooltip: _playing ? 'Pause' : 'Lecture',
            onPressed: _ended ? _replay : _player.playOrPause,
            icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
          ),
          IconButton(tooltip: 'Reculer de 10 secondes',
            onPressed: () => _player.seek(Duration(milliseconds:
              (_position.inMilliseconds - 10000).clamp(0, _duration.inMilliseconds).toInt())),
            icon: const Icon(Icons.replay_10)),
          IconButton(tooltip: 'Avancer de 10 secondes',
            onPressed: () => _player.seek(Duration(milliseconds:
              (_position.inMilliseconds + 10000).clamp(0, _duration.inMilliseconds).toInt())),
            icon: const Icon(Icons.forward_10)),
          const Spacer(),
          SizedBox(
            width: 85,
            child: Slider(
              value: _volume,
              max: 100,
              onChanged: (value) {
                setState(() => _volume = value);
                unawaited(_player.setVolume(value));
              },
            ),
          ),
          IconButton(tooltip: 'Plein écran',
            onPressed: () => _videoKey.currentState?.toggleFullscreen(),
            icon: const Icon(Icons.fullscreen)),
        ],
      ),
    ],
  );
}
