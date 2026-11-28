import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/environment.dart';
import '../../../../core/config/environment_providers.dart';
import '../../../../core/network/api_client.dart';
import '../data/replay_repositories.dart';
import '../domain/media_models.dart';
import '../domain/replay_repository.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final c = ApiClient(ApiConfig.forEnvironment(ref.watch(environmentProvider)));
  ref.onDispose(c.close);
  return c;
});
final vodApiClientProvider = Provider<ApiClient>((ref) {
  final c = ApiClient(const ApiConfig(baseUrl: VodConfig.apiBaseUrl));
  ref.onDispose(c.close);
  return c;
});
final replayRepositoryProvider = Provider<ReplayRepository>(
  (ref) => ref.watch(environmentProvider) == AppEnvironment.mock
      ? MockReplayRepository()
      : RestReplayRepository(ref.watch(vodApiClientProvider)),
);
final replayCatalogueProvider = FutureProvider<List<Replay>>(
  (ref) => ref.watch(replayRepositoryProvider).getReplays(),
);
final replayDetailsProvider = FutureProvider.autoDispose.family<Replay, String>(
  (ref, id) => ref.watch(replayRepositoryProvider).getReplay(id),
);
