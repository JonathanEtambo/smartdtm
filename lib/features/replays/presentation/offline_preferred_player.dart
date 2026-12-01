import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/member_account.dart';
import '../data/guest_media_access.dart';
import '../data/secure_offline_video_store.dart';
import '../data/media_view_tracker.dart';
import '../domain/media_models.dart';
import 'hosted_video_player.dart';
import 'member_video_player.dart';

class OfflinePreferredPlayer extends ConsumerStatefulWidget {
  const OfflinePreferredPlayer({super.key, required this.replay, this.autoplay = false,
    this.onProgress, this.onStarted});
  final Replay replay;
  final bool autoplay;
  final ValueChanged<Duration>? onProgress;
  final VoidCallback? onStarted;
  @override
  ConsumerState<OfflinePreferredPlayer> createState() => _OfflinePreferredPlayerState();
}
class _OfflinePreferredPlayerState extends ConsumerState<OfflinePreferredPlayer> {
  SecureOfflineVideoStore? store;
  OfflinePlayback? playback;
  String? checkedAccount;
  bool checking = false;
  void _started() {
    unawaited(MediaViewTracker.record(kind: 'replay', id: widget.replay.id));
    widget.onStarted?.call();
  }
  @override
  void dispose() { playback?.close(); store?.close(); super.dispose(); }

  Future<void> _check(String accountKey) async {
    final account = ref.read(memberAccountProvider);
    try {
      final current = store ??= await SecureOfflineVideoStore.forCurrentDevice();
      OfflinePlayback? local;
      final guest = await GuestOfflineProfile.id;
      for (final member in [guest, if (account.offlineTenantId == widget.replay.tenantId && account.offlineMemberId != null) account.offlineMemberId!]) {
        local = await current.openPlayback(tenant: widget.replay.tenantId,
          member: member, videoId: widget.replay.id);
        if (local != null) break;
      }
      if (!mounted || checkedAccount != accountKey) { await local?.close(); return; }
      if (playback != null) await playback!.close();
      setState(() { playback = local; checking = false; });
    } catch (_) { if (mounted) setState(() => checking = false); }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.read(memberAccountProvider);
    return ListenableBuilder(listenable: account, builder: (context, _) {
      final accountKey = '${widget.replay.tenantId}:${account.offlineTenantId}:${account.offlineMemberId}';
      if (accountKey != checkedAccount) {
        checkedAccount = accountKey;
        final old = playback;
        playback = null;
        checking = true;
        if (old != null) old.close();
        if (checking) { WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _check(accountKey);
        }); }
      }
      if (checking) { return const AspectRatio(aspectRatio: 16 / 9,
        child: Center(child: CircularProgressIndicator())); }
      final local = playback;
      if (local != null) { return HostedVideoPlayer(url: local.url,
        autoplay: widget.autoplay, onProgress: widget.onProgress, onStarted: _started); }
      return MemberVideoPlayer(url: widget.replay.videoUrl, autoplay: widget.autoplay,
        onProgress: widget.onProgress, onStarted: _started);
    });
  }
}
