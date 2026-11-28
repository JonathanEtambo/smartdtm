import 'media_models.dart';

abstract interface class ReplayRepository {
  Future<List<Replay>> getReplays();
  Future<Replay> getReplay(String id);
  Future<List<Replay>> search(String query, String language);
}
