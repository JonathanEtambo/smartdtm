import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../app/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../replays/domain/media_models.dart';

/// A fullscreen presentation of an already initialized controller.
///
/// This widget never creates or disposes the controller: ownership remains in
/// [CommonVideoPlayer], so entering fullscreen cannot open a second HLS stream.
class FullscreenVideoPage extends StatefulWidget {
  const FullscreenVideoPage({
    super.key,
    required this.controller,
    required this.purpose,
    this.captionText,
  });

  final VideoPlayerController controller;
  final MediaPurpose purpose;
  final ValueListenable<String?>? captionText;

  @override
  State<FullscreenVideoPage> createState() => _FullscreenVideoPageState();
}

class _FullscreenVideoPageState extends State<FullscreenVideoPage> {
  Timer? _controlsTimer;
  bool _controlsVisible = true;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_videoChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _enterFullscreen());
  }

  Future<void> _enterFullscreen() async {
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _scheduleControlsHide();
  }

  Future<void> _restoreSystemUi() async {
    if (_restored) return;
    _restored = true;
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  Future<void> _exit() async {
    await _restoreSystemUi();
    if (mounted) Navigator.of(context).pop();
  }

  void _videoChanged() {
    if (mounted) setState(() {});
  }

  void _showControls() {
    setState(() => _controlsVisible = true);
    _scheduleControlsHide();
  }

  void _scheduleControlsHide() {
    _controlsTimer?.cancel();
    _controlsTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.controller.value.isPlaying) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    widget.controller.removeListener(_videoChanged);
    _restoreSystemUi();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final value = widget.controller.value;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _showControls,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: value.aspectRatio == 0
                      ? 16 / 9
                      : value.aspectRatio,
                  child: VideoPlayer(widget.controller),
                ),
              ),
              if (value.isBuffering)
                const Center(child: CircularProgressIndicator()),
              if (widget.purpose == MediaPurpose.live)
                Positioned(left: 20, top: 20, child: _LiveBadge(label: t.live)),
              if (widget.captionText != null)
                Positioned(
                  left: 48,
                  right: 48,
                  bottom: 72,
                  child: ValueListenableBuilder<String?>(
                    valueListenable: widget.captionText!,
                    builder: (_, text, _) => text == null || text.isEmpty
                        ? const SizedBox.shrink()
                        : Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .78),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                child: Text(
                                  text,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: IgnorePointer(
                  ignoring: !_controlsVisible,
                  child: ColoredBox(
                    color: Colors.black26,
                    child: Stack(
                      children: [
                        Center(
                          child: IconButton.filled(
                            tooltip: value.isPlaying ? t.pause : t.play,
                            onPressed: () => value.isPlaying
                                ? widget.controller.pause()
                                : widget.controller.play(),
                            iconSize: 34,
                            icon: Icon(
                              value.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 16,
                          top: 16,
                          child: IconButton.filledTonal(
                            key: const Key('fullscreen-exit-button'),
                            tooltip: t.exitFullscreen,
                            onPressed: _exit,
                            icon: const Icon(Icons.fullscreen_exit_rounded),
                          ),
                        ),
                        Positioned(
                          left: 16,
                          bottom: 16,
                          child: IconButton(
                            tooltip: value.volume == 0 ? t.unmute : t.mute,
                            color: Colors.white,
                            onPressed: () => widget.controller.setVolume(
                              value.volume == 0 ? 1 : 0,
                            ),
                            icon: Icon(
                              value.volume == 0
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                            ),
                          ),
                        ),
                        if (widget.purpose != MediaPurpose.live)
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: VideoProgressIndicator(
                              widget.controller,
                              allowScrubbing: true,
                              colors: const VideoProgressColors(
                                playedColor: AppColors.electricCyan,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.liveRed,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.circle, size: 8, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}
