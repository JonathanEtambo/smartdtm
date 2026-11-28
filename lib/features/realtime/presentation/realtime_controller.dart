import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../data/websocket_service.dart';
import '../domain/realtime_models.dart';

class RealtimeController extends ChangeNotifier {
  RealtimeController(
    this.service, {
    required this.channelId,
    required this.targetType,
    required this.targetId,
  }) : sessionId = _session() {
    _subscription = service.events.listen(_onEvent);
  }
  final WebSocketService service;
  final String channelId, targetType, targetId, sessionId;
  late final StreamSubscription _subscription;
  RealtimeState state = const RealtimeState();
  int _lastSequence = -1;
  Future<void> start() async {
    await service.connect();
    service.join(channelId, sessionId);
  }

  void reaction(LiveReaction value) {
    final next = state.reaction == value ? null : value;
    service.react(targetType, targetId, next?.name);
    state = state.copyWith(reaction: next, clearReaction: next == null);
    notifyListeners();
  }

  void subtitles(String? language) {
    final old = state.subtitleLanguage;
    if (old != null) service.unsubscribeSubtitles(channelId, old);
    if (language == null) {
      state = state.copyWith(clearSubtitle: true);
      notifyListeners();
      return;
    }
    service.subscribeSubtitles(channelId, language);
    state = state.copyWith(subtitleLanguage: language, clearSubtitle: true);
    notifyListeners();
  }

  void _onEvent(Map<String, dynamic> event) {
    switch (event['type']) {
      case 'connected':
        state = state.copyWith(connected: true);
      case 'disconnected':
        state = state.copyWith(connected: false);
      case 'viewer_count':
        if (event['channel_id'] == channelId) {
          state = state.copyWith(
            viewerCount: (event['count'] as num?)?.toInt(),
          );
        }
      case 'reaction_update':
        if ('${event['target_id']}' == targetId) {
          state = state.copyWith(
            likes: (event['likes'] as num?)?.toInt(),
            dislikes: (event['dislikes'] as num?)?.toInt(),
          );
        }
      case 'subtitle_segment':
        if (event['channel_id'] == channelId) {
          final sequence = (event['sequence'] as num?)?.toInt() ?? 0;
          if (sequence > _lastSequence) {
            _lastSequence = sequence;
            state = state.copyWith(subtitleText: '${event['text'] ?? ''}');
          }
        }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    service.leave();
    _subscription.cancel();
    service.close();
    super.dispose();
  }

  static String _session() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }
}
