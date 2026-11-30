import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/offline_download_manager.dart';
import '../data/secure_offline_video_store.dart';
import '../domain/media_models.dart';
import 'hosted_video_player.dart';
import '../../bible/presentation/bible_screen.dart';
import '../../bible/presentation/notes_screen.dart';

class OfflineReplayActions extends ConsumerWidget {
  const OfflineReplayActions({super.key, required this.replay});
  final Replay replay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(offlineDownloadManagerProvider);
    return AnimatedBuilder(animation: manager, builder: (context, _) {
      final job = manager.forReplay(replay);
      if (job?.phase == DownloadPhase.completed) {
        return OutlinedButton.icon(onPressed: () => context.push('/downloads'),
          icon: const Icon(Icons.download_done), label: const Text('Mes téléchargements'));
      }
      if (job?.phase == DownloadPhase.downloading) {
        return OutlinedButton.icon(onPressed: () => manager.start(replay),
          icon: const Icon(Icons.downloading),
          label: Text('Téléchargement ${(job!.progress * 100).round()} %'));
      }
      return OutlinedButton.icon(onPressed: () => manager.start(replay),
        icon: const Icon(Icons.download_outlined), label: const Text('Télécharger'));
    });
  }
}
class OfflinePlayerPage extends StatefulWidget {
  const OfflinePlayerPage({super.key, required this.title, required this.playback, this.videoId});
  final String title;
  final OfflinePlayback playback;
  final String? videoId;
  @override
  State<OfflinePlayerPage> createState() => _OfflinePlayerPageState();
}
class _OfflinePlayerPageState extends State<OfflinePlayerPage> {
  bool companionOpen = false;
  int companion = 0;
  @override
  void dispose() { widget.playback.close(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF071321), surface = Color(0xFF10243E);
    const gold = Color(0xFFD4AA68), muted = Color(0xFFA9BDD5);
    return Scaffold(
      backgroundColor: navy,
      appBar: AppBar(title: Text(widget.title), backgroundColor: navy,
        foregroundColor: Colors.white),
      body: LayoutBuilder(builder: (context, limits) {
        final content = ListView(padding: const EdgeInsets.all(16), children: [
          Container(padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(colors: [Color(0xFF17365D), Color(0xFF0D203A)])),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('LECTURE HORS CONNEXION',
                style: TextStyle(color: gold, fontSize: 11, fontWeight: FontWeight.w800,
                  letterSpacing: 1.3)),
              const SizedBox(height: 8),
              Text(widget.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.white, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Vidéo enregistrée sur cet appareil',
                style: TextStyle(color: muted)),
            ])),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ColoredBox(
              color: Colors.black,
              child: Theme(
                data: Theme.of(context).copyWith(
                  iconTheme: const IconThemeData(color: Colors.white),
                  sliderTheme: SliderTheme.of(context).copyWith(
                    activeTrackColor: gold, thumbColor: gold),
                ),
                child: HostedVideoPlayer(url: widget.playback.url),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            OutlinedButton.icon(onPressed: () => setState(() { companion = 0; companionOpen = true; }),
              icon: const Icon(Icons.menu_book_outlined), label: const Text('Bible')),
            OutlinedButton.icon(onPressed: () => setState(() { companion = 1; companionOpen = true; }),
              icon: const Icon(Icons.edit_note), label: const Text('Notes')),
          ]),
        ]);
        final panel = DecoratedBox(
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            Row(children: [
              Expanded(child: TextButton(onPressed: () => setState(() => companion = 0),
                child: const Text('Bible'))),
              Expanded(child: TextButton(onPressed: () => setState(() => companion = 1),
                child: const Text('Notes'))),
              IconButton(tooltip: 'Fermer le panneau', onPressed: () => setState(() => companionOpen = false),
                icon: const Icon(Icons.close, color: Colors.white)),
            ]),
            Expanded(child: IndexedStack(index: companion, children: [
              BibleScreen(embedded: true, onOpenNotes: () => setState(() => companion = 1)),
              NotesScreen(embedded: true,
                videoId: widget.videoId == null ? null : 'smartdtm-hosted:${widget.videoId}'),
            ])),
          ]));
        if (limits.maxWidth >= 900) { return Row(children: [
          Expanded(child: Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980), child: content))),
          if (companionOpen) SizedBox(width: (limits.maxWidth * .42).clamp(360, 600).toDouble(),
            child: Padding(padding: const EdgeInsets.all(16), child: panel)),
        ]); }
        return Column(children: [
          Expanded(child: content),
          if (companionOpen) Expanded(child: Padding(
            padding: const EdgeInsets.all(12), child: panel)),
        ]);
      }),
    );
  }
}
