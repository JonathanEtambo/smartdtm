import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_gradients.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_shadows.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/branding_media_config.dart';
import '../../../core/widgets/chbp_logo.dart';
import '../../../l10n/app_localizations.dart';
import '../../replays/domain/media_models.dart';

class PremiumBroadcastHero extends StatefulWidget {
  const PremiumBroadcastHero({
    super.key,
    required this.program,
    required this.language,
    required this.onWatchLive,
    required this.onPrograms,
    this.enableVideo = true,
  });
  final Program program;
  final String language;
  final VoidCallback onWatchLive, onPrograms;
  final bool enableVideo;
  @override
  State<PremiumBroadcastHero> createState() => _PremiumBroadcastHeroState();
}

class _PremiumBroadcastHeroState extends State<PremiumBroadcastHero> {
  VideoPlayerController? _controller;
  bool _failed = false;
  bool _active = true;
  @override
  void initState() {
    super.initState();
    if (widget.enableVideo && BrandingMediaConfig.useLocalPreview) {
      _open();
    }
  }

  Future<void> _open() async {
    final c = VideoPlayerController.asset(
      BrandingMediaConfig.localPreviewAsset,
    );
    _controller = c;
    try {
      await c.initialize();
      await c.setVolume(0);
      await c.setLooping(true);
      if (mounted && _active) {
        await c.play();
        setState(() {});
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = TickerMode.of(context);
    if (next != _active) {
      _active = next;
      next ? _controller?.play() : _controller?.pause();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = _controller;
    final ready = c?.value.isInitialized == true && !_failed;
    return Semantics(
      container: true,
      label: '${t.liveNow}: ${widget.program.title.resolve(widget.language)}',
      child: Container(
        height: 330,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          boxShadow: AppShadows.premium,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (ready)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: c!.value.size.width,
                  height: c.value.size.height,
                  child: VideoPlayer(c),
                ),
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: AppGradients.chbpPremium,
                ),
                child: const Center(child: ChbpLogo(size: 150)),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(gradient: AppGradients.videoOverlay),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: ChbpLogo(
                          size: 40,
                          showPlatformName: true,
                          showConnectLabel: false,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _LiveBadge(label: t.live.toUpperCase()),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    widget.program.title.resolve(widget.language),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.program.description.resolve(widget.language),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) =>
                        constraints.maxWidth < 370
                        ? _VerticalActions(t: t, widget: widget)
                        : _HorizontalActions(t: t, widget: widget),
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

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.liveRed,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.circle, color: Colors.white, size: 9),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _VerticalActions extends StatelessWidget {
  const _VerticalActions({required this.t, required this.widget});
  final AppLocalizations t;
  final PremiumBroadcastHero widget;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: widget.onWatchLive,
          icon: const Icon(Icons.play_arrow),
          label: Text(t.watchLive),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
          onPressed: widget.onPrograms,
          icon: const Icon(Icons.calendar_month),
          label: Text(t.programs),
        ),
      ),
    ],
  );
}

class _HorizontalActions extends StatelessWidget {
  const _HorizontalActions({required this.t, required this.widget});
  final AppLocalizations t;
  final PremiumBroadcastHero widget;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: FilledButton.icon(
          onPressed: widget.onWatchLive,
          icon: const Icon(Icons.play_arrow),
          label: Text(
            t.watchLive,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white54),
          ),
          onPressed: widget.onPrograms,
          icon: const Icon(Icons.calendar_month),
          label: Text(t.programs, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    ],
  );
}
