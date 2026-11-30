import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/config/environment.dart';
import '../domain/media_models.dart';
import '../data/offline_download_manager.dart';
import 'offline_replay_actions.dart';

/// Shared controls for catalogue, detail, playlist and player.
class ReplayVideoActions extends ConsumerWidget {
  const ReplayVideoActions({super.key, required this.replay, this.onPlay, this.compact = false});
  final Replay replay;
  final VoidCallback? onPlay;
  final bool compact;

  bool get _protected => replay.tenantId > 0 &&
      RegExp(r'^/api/v1/media/replays/\d+/stream$').hasMatch(Uri.tryParse(replay.videoUrl)?.path ?? '');

  String? get _shareLink {
    final raw = replay.shareUrl;
    final uri = raw == null ? null : Uri.tryParse(raw);
    return uri != null && uri.scheme == 'https' && uri.host == Uri.parse(VodConfig.siteUrl).host &&
        RegExp(r'^/v/[A-Za-z0-9_-]{48}$').hasMatch(uri.path)
        ? raw : null;
  }

  void _notice(BuildContext context, String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  void _share(BuildContext context) {
    final link = _shareLink;
    if (link == null) {
      _notice(context, 'Le lien SmartDTM n’est pas encore configuré sur le serveur.');
      return;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      Clipboard.setData(ClipboardData(text: link)).then((_) {
        if (context.mounted) _notice(context, 'Lien SmartDTM copié.');
      }).catchError((Object _) {
        if (context.mounted) _notice(context, 'Copie du lien impossible.');
      });
    } else {
      SharePlus.instance.share(ShareParams(text: link));
    }
  }

  void _download(BuildContext context, WidgetRef ref) {
    if (!replay.downloadAllowed) {
      _notice(context, 'Le téléchargement n’est pas autorisé pour cette vidéo.');
    } else if (!_protected) {
      _notice(context, 'Le téléchargement privé n’est pas encore activé sur le serveur SmartDTM.');
    } else {
      ref.read(offlineDownloadManagerProvider).start(replay);
      _notice(context, 'Téléchargement lancé. Vous pouvez continuer à utiliser SmartDTM.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (compact) { return Row(mainAxisSize: MainAxisSize.min, children: [
      if (onPlay != null) IconButton(tooltip: 'Lire', onPressed: onPlay, icon: const Icon(Icons.play_arrow)),
      IconButton(tooltip: replay.downloadAllowed ? 'Télécharger' : 'Téléchargement non autorisé',
        onPressed: () => _download(context, ref),
        icon: const Icon(Icons.download_outlined)),
      IconButton(tooltip: _shareLink == null ? 'Lien SmartDTM indisponible' : 'Partager',
        onPressed: () => _share(context), icon: const Icon(Icons.share_outlined)),
    ]); }
    return Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (onPlay != null) FilledButton.icon(onPressed: onPlay,
        icon: const Icon(Icons.play_arrow), label: const Text('Lire')),
      if (_protected && replay.downloadAllowed) OfflineReplayActions(replay: replay)
      else OutlinedButton.icon(onPressed: () => _download(context, ref),
        icon: const Icon(Icons.download_outlined), label: const Text('Télécharger')),
      OutlinedButton.icon(onPressed: () => _share(context),
        icon: const Icon(Icons.share_outlined), label: Text(
          !kIsWeb && defaultTargetPlatform == TargetPlatform.windows ? 'Copier le lien' : 'Partager')),
    ]);
  }
}
