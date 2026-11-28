import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'replay_providers.dart';
import 'vod_playlists.dart';

class HostedHomePreview extends ConsumerWidget {
  const HostedHomePreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(replayCatalogueProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'Dernières rediffusions',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: 'Actualiser les vidéos',
              onPressed: () {
                ref.invalidate(replayCatalogueProvider);
                ref.invalidate(vodPlaylistsProvider);
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        catalogue.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Catalogue du site indisponible pour le moment.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
          data: (videos) => videos.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Aucune rediffusion publiée pour le moment.'),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final columns = width >= 780
                        ? 3
                        : width >= 480
                        ? 2
                        : 1;
                    final cardWidth = (width - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final video in videos.take(6))
                          SizedBox(
                            width: cardWidth,
                            child: Card(
                              margin: EdgeInsets.zero,
                              child: InkWell(
                                onTap: () async {
                                  await context.push('/replay/${video.id}');
                                  if (context.mounted) {
                                    ref.invalidate(replayCatalogueProvider);
                                  }
                                },
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    AspectRatio(
                                      aspectRatio: 16 / 9,
                                      child: video.thumbnailUrl.isEmpty
                                          ? const Icon(
                                              Icons.ondemand_video_outlined,
                                              size: 48,
                                            )
                                          : Image.network(
                                              video.thumbnailUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  const Icon(
                                                    Icons
                                                        .ondemand_video_outlined,
                                                    size: 48,
                                                  ),
                                            ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(
                                        video.title.resolve('fr'),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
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
        ),
        const VodPlaylistStrip(),
      ],
    );
  }
}
