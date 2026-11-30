import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/media_models.dart';
import 'guest_media_access.dart';
import 'secure_offline_video_store.dart';

enum DownloadPhase { downloading, completed, failed, cancelled }

class OfflineDownloadJob {
  OfflineDownloadJob(this.replay);
  final Replay replay;
  DownloadPhase phase = DownloadPhase.downloading;
  int receivedBytes = 0;
  String? error;
  bool hidden = false;
  bool cancelRequested = false;
  String get key => '${replay.tenantId}:${replay.id}';
  double get progress => replay.expectedBytes == null || replay.expectedBytes! <= 0
      ? 0 : (receivedBytes / replay.expectedBytes!).clamp(0, 1);
}

class OfflineDownloadManager extends ChangeNotifier {
  final Map<String, OfflineDownloadJob> _jobs = {};
  Iterable<OfflineDownloadJob> get jobs => _jobs.values;
  OfflineDownloadJob? forReplay(Replay replay) => _jobs['${replay.tenantId}:${replay.id}'];
  OfflineDownloadJob? get visibleJob {
    for (final job in _jobs.values.toList().reversed) {
      if (!job.hidden && job.phase == DownloadPhase.downloading) return job;
    }
    for (final job in _jobs.values.toList().reversed) {
      if (!job.hidden) return job;
    }
    return null;
  }

  void start(Replay replay) {
    final key = '${replay.tenantId}:${replay.id}';
    final existing = _jobs[key];
    if (existing?.phase == DownloadPhase.downloading ||
        existing?.phase == DownloadPhase.completed) {
      existing!.hidden = false;
      notifyListeners();
      return;
    }
    final job = OfflineDownloadJob(replay);
    _jobs[key] = job;
    notifyListeners();
    unawaited(_run(job));
  }

  void hide(OfflineDownloadJob job) { job.hidden = true; notifyListeners(); }
  void cancel(OfflineDownloadJob job) { job.cancelRequested = true; notifyListeners(); }
  void forget(int tenant, String videoId) {
    final key = '$tenant:$videoId';
    if (_jobs[key]?.phase == DownloadPhase.downloading) return;
    if (_jobs.remove(key) != null) notifyListeners();
  }

  Future<void> _run(OfflineDownloadJob job) async {
    SecureOfflineVideoStore? store;
    final replay = job.replay;
    try {
      final stream = Uri.tryParse(replay.videoUrl);
      if (stream == null || stream.scheme != 'https' ||
          !RegExp(r'^/api/v1/media/replays/\d+/stream$').hasMatch(stream.path) ||
          replay.expectedBytes == null || replay.expectedSha256 == null || replay.mediaVersion == null) {
        throw const FormatException('Informations de téléchargement incomplètes.');
      }
      final member = await GuestOfflineProfile.id;
      store = await SecureOfflineVideoStore.forCurrentDevice();
      if ((await store.list(tenant: replay.tenantId, member: member))
          .any((video) => video.id == replay.id)) {
        job.phase = DownloadPhase.completed;
        return;
      }
      final download = stream.replace(path: stream.path.replaceFirst(RegExp(r'/stream$'), '/download'));
      final token = await GuestMediaAccess.grant(stream, download: true);
      if (job.cancelRequested) throw const DownloadInterrupted();
      await store.download(tenant: replay.tenantId, member: member, videoId: replay.id,
        title: replay.title.resolve('fr'), url: download, token: token,
        expectedBytes: replay.expectedBytes!, expectedSha256: replay.expectedSha256!,
        mediaVersion: replay.mediaVersion!, thumbnailUrl: replay.thumbnailUrl,
        cancelled: () => job.cancelRequested,
        onProgress: (received, _) { job.receivedBytes = received; notifyListeners(); });
      await GuestOfflineProfile.rememberTenant(replay.tenantId);
      job.phase = DownloadPhase.completed;
      job.hidden = false;
    } on DownloadInterrupted {
      job.phase = DownloadPhase.cancelled;
      job.error = 'Téléchargement interrompu. Vous pourrez le reprendre.';
    } catch (error) {
      job.phase = DownloadPhase.failed;
      job.error = error is FormatException ? error.message : 'Téléchargement impossible. Réessayez.';
      debugPrint('SmartDTM offline download failed: $error');
    } finally {
      store?.close();
      notifyListeners();
    }
  }
}

final offlineDownloadManagerProvider = Provider<OfflineDownloadManager>((ref) {
  final manager = OfflineDownloadManager();
  ref.onDispose(manager.dispose);
  return manager;
});
