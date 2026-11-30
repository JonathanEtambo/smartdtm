import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/offline_download_manager.dart';

class DownloadProgressOverlay extends ConsumerWidget {
  const DownloadProgressOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(offlineDownloadManagerProvider);
    return AnimatedBuilder(animation: manager, builder: (context, _) {
      final job = manager.visibleJob;
      if (job == null) return const SizedBox.shrink();
      final active = job.phase == DownloadPhase.downloading;
      final complete = job.phase == DownloadPhase.completed;
      return Align(alignment: Alignment.bottomRight, child: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 350),
          child: Material(
            color: const Color(0xFF10243E), elevation: 16,
            borderRadius: BorderRadius.circular(16), clipBehavior: Clip.antiAlias,
            child: Padding(padding: const EdgeInsets.all(14), child: Column(
              mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(complete ? Icons.download_done : active ? Icons.downloading : Icons.error_outline,
                    color: const Color(0xFFD4AA68)),
                  const SizedBox(width: 9),
                  Expanded(child: Text(job.replay.title.resolve('fr'), maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                  IconButton(tooltip: 'Masquer', onPressed: () => manager.hide(job),
                    icon: const Icon(Icons.close, color: Colors.white70)),
                ]),
                Text(complete ? 'Vidéo enregistrée · Mes téléchargements'
                    : active ? 'Téléchargement en cours · ${(job.progress * 100).round()} %'
                    : job.error ?? 'Téléchargement interrompu.',
                  style: const TextStyle(color: Color(0xFFA9BDD5), fontSize: 12)),
                if (active) ...[
                  const SizedBox(height: 9),
                  LinearProgressIndicator(value: job.progress,
                    backgroundColor: Colors.white24, color: const Color(0xFFD4AA68)),
                  Align(alignment: Alignment.centerRight,
                    child: TextButton(onPressed: () => manager.cancel(job),
                      child: Text(job.cancelRequested ? 'Annulation…' : 'Annuler'))),
                ] else if (!complete) TextButton(
                  onPressed: () => manager.start(job.replay), child: const Text('Réessayer')),
              ],
            ))),
          )),
      );
    });
  }
}
