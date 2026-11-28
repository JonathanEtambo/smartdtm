import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class WebSocketService {
  WebSocketService(
    this.url, {
    this.heartbeatInterval = const Duration(seconds: 15),
  });
  final String url;
  final Duration heartbeatInterval;
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Timer? _heartbeat;
  Timer? _reconnect;
  int _attempt = 0;
  bool _closed = false;
  Map<String, dynamic>? _join;
  final Set<String> _subtitleSubscriptions = {};
  Stream<Map<String, dynamic>> get events => _events.stream;
  Future<void> connect() async {
    if (url.isEmpty || _closed) return;
    try {
      final channel = WebSocketChannel.connect(Uri.parse(url));
      await channel.ready;
      _channel = channel;
      _attempt = 0;
      _events.add({'type': 'connected'});
      _subscription = channel.stream.listen(
        _receive,
        onError: (_) => _lost(),
        onDone: _lost,
      );
      _heartbeat = Timer.periodic(
        heartbeatInterval,
        (_) => send({'type': 'heartbeat'}),
      );
      if (_join != null) send(_join!);
      for (final value in _subtitleSubscriptions) {
        final parts = value.split('|');
        send({
          'type': 'subtitle_subscribe',
          'channel_id': parts[0],
          'language': parts[1],
        });
      }
    } catch (error) {
      if (kDebugMode) debugPrint('[REALTIME] connect failed: $error');
      _lost();
    }
  }

  void send(Map<String, dynamic> message) {
    final channel = _channel;
    if (channel == null) return;
    channel.sink.add(jsonEncode({...message, 'protocol_version': 1}));
  }

  void join(String channelId, String sessionId) {
    _join = {
      'type': 'join_channel',
      'channel_id': channelId,
      'session_id': sessionId,
    };
    send(_join!);
  }

  void leave() {
    send({'type': 'leave_channel'});
    _join = null;
  }

  void react(String type, String id, String? reaction) => send({
    'type': 'reaction',
    'target_type': type,
    'target_id': id,
    'reaction': reaction,
  });
  void subscribeSubtitles(String channelId, String language) {
    _subtitleSubscriptions.add('$channelId|$language');
    send({
      'type': 'subtitle_subscribe',
      'channel_id': channelId,
      'language': language,
    });
  }

  void unsubscribeSubtitles(String channelId, String language) {
    _subtitleSubscriptions.remove('$channelId|$language');
    send({
      'type': 'subtitle_unsubscribe',
      'channel_id': channelId,
      'language': language,
    });
  }

  void _receive(dynamic raw) {
    try {
      final data = jsonDecode(raw.toString());
      if (data is Map<String, dynamic>) _events.add(data);
    } catch (_) {}
  }

  void _lost() {
    _subscription?.cancel();
    _heartbeat?.cancel();
    _channel = null;
    if (_closed) return;
    _events.add({'type': 'disconnected'});
    final seconds = min(30, 1 << min(_attempt++, 5));
    _reconnect?.cancel();
    _reconnect = Timer(Duration(seconds: seconds), connect);
  }

  Future<void> close() async {
    _closed = true;
    _reconnect?.cancel();
    _heartbeat?.cancel();
    await _subscription?.cancel();
    await _channel?.sink.close();
    await _events.close();
  }
}
