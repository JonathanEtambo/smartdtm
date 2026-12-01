import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../data/hosted_media_url.dart';
import '../data/replay_dto.dart';
import '../data/replay_repositories.dart';
import '../domain/media_models.dart';
import 'offline_preferred_player.dart';
import 'replay_providers.dart';
import 'replay_video_actions.dart';
import '../../bible/data/local_bible_store.dart';
import '../../bible/presentation/bible_screen.dart';
import '../../bible/presentation/notes_screen.dart';

const _navy = Color(0xFF071321);
const _surface = Color(0xFF10243E);
const _selected = Color(0xFF214267);
const _gold = Color(0xFFD4AA68);
const _muted = Color(0xFFA9BDD5);

class VodPlaylist {
  const VodPlaylist(
    this.id,
    this.title,
    this.description,
    this.videoCount,
    this.preview,
    this.thumbnailUrl,
    this.latestAt,
  );
  final int id;
  final String title, description;
  final int videoCount;
  final List<Replay> preview;
  final String? thumbnailUrl;
  final DateTime? latestAt;
}

final vodPlaylistsProvider = FutureProvider<List<VodPlaylist>>((ref) async {
  final response = await ref.watch(vodApiClientProvider).get('/vod-playlists');
  return ((response.data as List?) ?? const []).whereType<Map>().map((raw) {
    final item = raw.cast<String, dynamic>();
    final preview = ((item['preview'] as List?) ?? const [])
        .whereType<Map>()
        .map((row) => row.cast<String, dynamic>())
        .where(isVerifiedHostedReplay)
        .map((row) => ReplayDto(row).toDomain())
        .toList();
    return VodPlaylist(
      (item['id'] as num).toInt(),
      '${item['title'] ?? ''}',
      '${item['description'] ?? ''}',
      (item['video_count'] as num?)?.toInt() ?? preview.length,
      preview,
      _coverUrl('${item['thumbnail'] ?? ''}') ??
          (preview.isEmpty ? null : preview.first.thumbnailUrl),
      preview.isEmpty ? null : preview.first.publishedAt,
    );
  }).toList();
});

String? _coverUrl(String raw) {
  if (raw.isEmpty) return null;
  final uri = Uri.tryParse(raw);
  if (uri != null &&
      uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty) {
    return uri.toString();
  }
  return HostedMediaUrl.resolve(raw)?.toString();
}

final vodPlaylistVideosProvider = FutureProvider.family<List<Replay>, int>((
  ref,
  id,
) async {
  final response = await ref
      .watch(vodApiClientProvider)
      .get('/vod-playlists/$id/videos');
  return ((response.data as List?) ?? const [])
      .whereType<Map>()
      .map((row) => row.cast<String, dynamic>())
      .where(isVerifiedHostedReplay)
      .map((row) => ReplayDto(row).toDomain())
      .toList();
});

class VodPlaylistStrip extends ConsumerWidget {
  const VodPlaylistStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(vodPlaylistsProvider)
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (_, _) => const Padding(
          padding: EdgeInsets.all(12),
          child: Text('Playlists du site indisponibles.'),
        ),
        data: (playlists) => playlists.isEmpty
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  Text(
                    'Playlists du site',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 760 ? 2 : 1;
                      final width =
                          (constraints.maxWidth - (columns - 1) * 12) / columns;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final playlist in playlists)
                            SizedBox(
                              width: width,
                              child: Card(
                                clipBehavior: Clip.antiAlias,
                                color: _surface,
                                elevation: 3,
                                child: InkWell(
                                  hoverColor: _selected,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          VodPlaylistScreen(playlist: playlist),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 96,
                                        height: 96,
                                        child: _PlaylistCover(
                                          playlist.thumbnailUrl,
                                        ),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                playlist.title,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                              Text(
                                                '${playlist.videoCount} vidéos lisibles',
                                                style: const TextStyle(
                                                  color: _muted,
                                                ),
                                              ),
                                              if (playlist.latestAt != null)
                                                Text(
                                                  DateFormat.yMd().format(
                                                    playlist.latestAt!
                                                        .toLocal(),
                                                  ),
                                                  style: const TextStyle(
                                                    color: _muted,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.only(right: 12),
                                        child: Icon(
                                          Icons.arrow_forward_ios,
                                          size: 16,
                                          color: _gold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
      );
}

class _PlaylistCover extends StatelessWidget {
  const _PlaylistCover(this.url);
  final String? url;
  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF071A3D), Color(0xFF1B4D8B)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Image.asset(
          'assets/branding/logo/smartdtm_logo.png',
          fit: BoxFit.contain,
        ),
      ),
    );
    if (url == null || url!.isEmpty) return fallback;
    return Image.network(
      url!,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class VodPlaylistScreen extends ConsumerStatefulWidget {
  const VodPlaylistScreen({super.key, required this.playlist});
  final VodPlaylist playlist;
  @override
  ConsumerState<VodPlaylistScreen> createState() => _VodPlaylistScreenState();
}

class _VodPlaylistScreenState extends ConsumerState<VodPlaylistScreen> {
  int selectedIndex = 0;
  int generation = 0;
  bool started = false;
  bool companionOpen = false;
  int companion = 0;
  List<BibleVerse> pendingVerses = const [];
  int pendingVerseGeneration = 0;

  void select(int index) => setState(() {
    selectedIndex = index;
    started = true;
    generation++;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _navy,
    appBar: AppBar(
      title: Text(widget.playlist.title),
      backgroundColor: _navy,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'Actualiser la playlist',
          onPressed: () =>
              ref.invalidate(vodPlaylistVideosProvider(widget.playlist.id)),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ref
        .watch(vodPlaylistVideosProvider(widget.playlist.id))
        .when(
          loading: () =>
              const Center(child: CircularProgressIndicator(color: _gold)),
          error: (_, _) => Center(
            child: FilledButton(
              onPressed: () =>
                  ref.invalidate(vodPlaylistVideosProvider(widget.playlist.id)),
              child: const Text('Réessayer'),
            ),
          ),
          data: (videos) {
            if (videos.isEmpty) {
              return const Center(
                child: Text(
                  'Aucune vidéo prête à lire dans cette playlist.',
                  style: TextStyle(color: _muted),
                ),
              );
            }
            final index = selectedIndex.clamp(0, videos.length - 1);
            final selected = videos[index];
            final player = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconTheme(
                  data: const IconThemeData(color: Colors.white),
                  child: SliderTheme(
                    data: SliderTheme.of(
                      context,
                    ).copyWith(activeTrackColor: _gold, thumbColor: _gold),
                    child: OfflinePreferredPlayer(
                      key: ValueKey('${selected.id}-$generation'),
                      replay: selected,
                      autoplay: started,
                      onStarted: () {
                        if (!started && mounted) setState(() => started = true);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  selected.title.resolve('fr'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  selected.shortDescription.resolve('fr'),
                  style: const TextStyle(color: _muted),
                ),
                const SizedBox(height: 4),
                Text('${selected.viewCount} ${selected.viewCount == 1 ? 'vue' : 'vues'} sur SmartDTM',
                  style: const TextStyle(color: _muted, fontSize: 12)),
                const SizedBox(height: 8),
                ReplayVideoActions(replay: selected),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(onPressed: () => setState(() { companionOpen = true; companion = 0; }),
                    icon: const Icon(Icons.menu_book_outlined), label: const Text('Bible')),
                  OutlinedButton.icon(onPressed: () => setState(() { companionOpen = true; companion = 1; }),
                    icon: const Icon(Icons.edit_note), label: const Text('Notes')),
                ]),
                if (!started)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: _navy,
                      ),
                      onPressed: () => select(index),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Lire'),
                    ),
                  ),
              ],
            );
            final tracks = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Dans cette playlist',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < videos.length; i++)
                  Card(
                    color: i == index ? _selected : _surface,
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [ListTile(
                      selected: i == index,
                      selectedTileColor: _selected,
                      hoverColor: _selected,
                      leading: SizedBox(
                        width: 76,
                        height: 48,
                        child: videos[i].thumbnailUrl.isEmpty
                            ? const _PlaylistCover(null)
                            : Image.network(
                                videos[i].thumbnailUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const _PlaylistCover(null),
                              ),
                      ),
                      title: Text(
                        '${i + 1}. ${videos[i].title.resolve('fr')}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        videos[i].duration > Duration.zero
                            ? '${videos[i].duration.inMinutes}:${(videos[i].duration.inSeconds % 60).toString().padLeft(2, '0')} · ${videos[i].viewCount} vues'
                            : '${videos[i].viewCount} vues',
                        style: const TextStyle(color: _muted),
                      ),
                      trailing: const Icon(Icons.play_arrow, color: _gold),
                      onTap: () => select(i),
                    ),
                    Padding(padding: const EdgeInsets.only(right: 8, bottom: 4),
                      child: Align(alignment: Alignment.centerRight,
                        child: ReplayVideoActions(replay: videos[i], compact: true,
                          onPlay: () => select(i)))),
                    ]),
                  ),
              ],
            );
            final companionPanel = DecoratedBox(
              decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(18)),
              child: Column(children: [
                Row(children: [
                  Expanded(child: TextButton.icon(onPressed: () => setState(() => companion = 0),
                    icon: const Icon(Icons.menu_book_outlined), label: const Text('Bible'))),
                  Expanded(child: TextButton.icon(onPressed: () => setState(() => companion = 1),
                    icon: const Icon(Icons.edit_note), label: const Text('Notes'))),
                  IconButton(tooltip: 'Fermer le panneau', onPressed: () => setState(() => companionOpen = false),
                    icon: const Icon(Icons.close)),
                ]),
                Expanded(child: IndexedStack(index: companion, children: [
                  BibleScreen(embedded: true, onOpenNotes: () => setState(() => companion = 1),
                    onAddToNote: (verses) => setState(() {
                      pendingVerses = verses; pendingVerseGeneration++; companion = 1;
                    })),
                  NotesScreen(key: ValueKey('${selected.id}-$pendingVerseGeneration'), embedded: true,
                    videoId: 'smartdtm-hosted:${selected.id}', verses: pendingVerses),
                ])),
              ]),
            );
            return LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 900;
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1400),
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF17365D), Color(0xFF0D203A)],
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 104,
                                  height: 104,
                                  child: _PlaylistCover(
                                    widget.playlist.thumbnailUrl,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.playlist.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      Text(
                                        widget.playlist.description,
                                        style: const TextStyle(color: _muted),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${videos.length} vidéos lisibles',
                                        style: const TextStyle(color: _gold),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 7, child: player),
                                const SizedBox(width: 20),
                                Expanded(flex: 4, child: companionOpen
                                  ? SizedBox(height: 560, child: companionPanel) : tracks),
                              ],
                            )
                          else ...[
                            player,
                            if (companionOpen) ...[
                              const SizedBox(height: 16),
                              SizedBox(height: 420, child: companionPanel),
                            ],
                            const SizedBox(height: 24),
                            tracks,
                          ],
                          if (wide && companionOpen) ...[
                            const SizedBox(height: 24),
                            tracks,
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
  );
}
