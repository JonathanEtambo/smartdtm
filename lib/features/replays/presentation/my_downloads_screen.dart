import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/member_account.dart';
import '../data/guest_media_access.dart';
import '../data/secure_offline_video_store.dart';
import '../data/offline_download_manager.dart';
import 'offline_replay_actions.dart';

class MyDownloadsScreen extends ConsumerStatefulWidget {
  const MyDownloadsScreen({super.key});
  @override
  ConsumerState<MyDownloadsScreen> createState() => _MyDownloadsScreenState();
}
class _MyDownloadsScreenState extends ConsumerState<MyDownloadsScreen> {
  SecureOfflineVideoStore? store;
  String? loadedAccount;
  Future<List<SecureOfflineVideo>>? items;
  bool showMember = false;
  Future<(int?, String)>? guestProfile;
  late final OfflineDownloadManager downloadManager;
  final Set<String> refreshedJobs = {};
  int? currentTenant;
  String? currentMember;
  @override
  void initState() {
    super.initState();
    guestProfile = _profile();
    downloadManager = ref.read(offlineDownloadManagerProvider);
    downloadManager.addListener(_onDownloadChanged);
  }
  void _onDownloadChanged() {
    if (!mounted) return;
    for (final job in downloadManager.jobs) {
      if (job.phase != DownloadPhase.completed || !refreshedJobs.add(job.key)) continue;
      final tenant = currentTenant, member = currentMember;
      if (tenant != null && member != null && tenant == job.replay.tenantId) _refresh(tenant, member);
    }
  }
  Future<(int?, String)> _profile() async => (await GuestOfflineProfile.tenant, await GuestOfflineProfile.id);
  @override
  void dispose() {
    downloadManager.removeListener(_onDownloadChanged);
    store?.close();
    super.dispose();
  }

  Future<List<SecureOfflineVideo>> _load(int tenant, String member) async {
    final current = store ??= await SecureOfflineVideoStore.forCurrentDevice();
    return current.list(tenant: tenant, member: member);
  }
  void _refresh(int tenant, String member) => setState(() { items = _load(tenant, member); });

  Future<void> _play(int tenant, String member, SecureOfflineVideo video) async {
    try {
      final current = store ??= await SecureOfflineVideoStore.forCurrentDevice();
      final playback = await current.openPlayback(tenant: tenant, member: member, videoId: video.id);
      if (playback == null) throw const FormatException('Video missing');
      if (!mounted) { await playback.close(); return; }
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
        OfflinePlayerPage(title: video.title, playback: playback, videoId: video.id)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cette vidéo est endommagée ou indisponible.')));
    }
  }
  Future<void> _remove(int tenant, String member, SecureOfflineVideo video) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Supprimer le téléchargement ?'), content: Text(video.title),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer'))]));
    if (confirmed != true) return;
    final current = store ??= await SecureOfflineVideoStore.forCurrentDevice();
    await current.remove(tenant: tenant, member: member, videoId: video.id);
    downloadManager.forget(tenant, video.id);
    if (mounted) _refresh(tenant, member);
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.read(memberAccountProvider);
    return Scaffold(appBar: AppBar(title: const Text('Mes téléchargements')),
      body: ListenableBuilder(listenable: account, builder: (context, _) =>
        FutureBuilder<(int?, String)>(future: guestProfile, builder: (context, profile) {
        if (profile.hasError) return const Center(child: Text('Profil local indisponible.'));
        if (!profile.hasData) return const Center(child: CircularProgressIndicator());
        final memberAvailable = account.offlineTenantId != null && account.offlineMemberId != null;
        final tenant = showMember && memberAvailable ? account.offlineTenantId : profile.data!.$1 ?? account.offlineTenantId;
        final member = showMember && memberAvailable ? account.offlineMemberId! : profile.data!.$2;
        currentTenant = tenant;
        currentMember = member;
        if (tenant == null) return const Center(child: Text('Aucune vidéo téléchargée.'));
        if ('$tenant:$member' != loadedAccount) {
          loadedAccount = '$tenant:$member';
          items = _load(tenant, member);
        }
        return FutureBuilder<List<SecureOfflineVideo>>(future: items, builder: (context, snapshot) {
          if (!snapshot.hasData) {
            if (snapshot.hasError) return const Center(child: Text('Téléchargements indisponibles.'));
            return const Center(child: CircularProgressIndicator());
          }
          final videos = snapshot.data!;
          return Column(children: [
            if (memberAvailable) SegmentedButton<bool>(segments: const [
              ButtonSegment(value: false, label: Text('Invité')),
              ButtonSegment(value: true, label: Text('Ancien compte')),
            ], selected: {showMember}, onSelectionChanged: (values) => setState(() => showMember = values.first)),
            Expanded(child: videos.isEmpty
              ? const Center(child: Text('Aucune vidéo téléchargée pour ce profil.'))
              : ListView.builder(padding: const EdgeInsets.all(16), itemCount: videos.length,
            itemBuilder: (context, index) {
              final video = videos[index];
              return Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                SizedBox(width: 84, height: 58, child: video.thumbnailFile == null
                  ? const Icon(Icons.ondemand_video, size: 36)
                  : Image.file(video.thumbnailFile!, fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(Icons.ondemand_video, size: 36))),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(video.title, style: Theme.of(context).textTheme.titleMedium),
                  Text('${(video.bytes / 1048576).toStringAsFixed(1)} Mo · Téléchargé ${video.downloadedAt?.toLocal().toString().split('.').first ?? ''}'),
                ])),
                IconButton(tooltip: 'Lire', onPressed: () => _play(tenant, member, video), icon: const Icon(Icons.play_arrow)),
                IconButton(tooltip: 'Supprimer', onPressed: () => _remove(tenant, member, video), icon: const Icon(Icons.delete_outline)),
              ])));
            })),
          ]);
        });
      })));
  }
}
