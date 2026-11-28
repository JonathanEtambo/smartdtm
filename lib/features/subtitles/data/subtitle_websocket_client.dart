import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../domain/subtitle_repository.dart';
import '../domain/subtitle_segment.dart';

typedef SubtitleSocketFactory = WebSocketChannel Function(Uri uri);

class SubtitleWebSocketClient implements SubtitleRepository {
  SubtitleWebSocketClient(
    this.wsBaseUrl, {
    SubtitleSocketFactory? socketFactory,
  }) : _socketFactory = socketFactory ?? WebSocketChannel.connect;
  final String wsBaseUrl;
  final SubtitleSocketFactory _socketFactory;
  final _segments = StreamController<SubtitleSegment>.broadcast();
  final _connections = StreamController<SubtitleConnectionState>.broadcast();
  WebSocketChannel? _socket;
  StreamSubscription? _subscription;
  Timer? _retry;
  String? _channelId;
  bool _closed = false;
  int _attempt = 0;
  @override
  Stream<SubtitleSegment> get segments => _segments.stream;
  @override
  Stream<SubtitleConnectionState> get connections => _connections.stream;
  @override
  Future<void> start({
    required String channelId,
    required String streamUrl,
    String sourceLanguage = 'auto',
  }) async {
    await _disconnectSocket();
    _channelId = channelId;
    _closed = false;
    _attempt = 0;
    await _connect();
  }

  Future<void> _connect() async {
    final id = _channelId;
    if (_closed || id == null) return;
    _connections.add(
      _attempt == 0
          ? SubtitleConnectionState.connecting
          : SubtitleConnectionState.reconnecting,
    );
    try {
      final socket = _socketFactory(
        Uri.parse('$wsBaseUrl/ws/subtitles/${Uri.encodeComponent(id)}'),
      );
      _socket = socket;
      await socket.ready.timeout(const Duration(seconds: 10));
      if (_closed) {
        await socket.sink.close();
        return;
      }
      _attempt = 0;
      _connections.add(SubtitleConnectionState.connected);
      _subscription = socket.stream.listen(
        _message,
        onError: (_) => _disconnected(),
        onDone: _disconnected,
        cancelOnError: true,
      );
    } catch (_) {
      _connections.add(SubtitleConnectionState.error);
      _scheduleRetry();
    }
  }

  void _message(Object? raw) {
    try {
      final value = jsonDecode(raw.toString());
      if (value is Map && value['type'] == 'subtitle') {
        _segments.add(SubtitleSegment.fromJson(value.cast<String, dynamic>()));
      }
    } catch (_) {
      /* malformed messages are ignored */
    }
  }

  void _disconnected() {
    if (_closed) return;
    _connections.add(SubtitleConnectionState.disconnected);
    _scheduleRetry();
  }

  void _scheduleRetry() {
    if (_closed || _retry?.isActive == true) return;
    final seconds = 1 << _attempt.clamp(0, 3);
    _attempt++;
    _retry = Timer(Duration(seconds: seconds), _connect);
  }

  @override
  Future<void> stop() async {
    _closed = true;
    await _disconnectSocket();
    _connections.add(SubtitleConnectionState.disconnected);
  }

  Future<void> _disconnectSocket() async {
    _retry?.cancel();
    _retry = null;
    await _subscription?.cancel();
    _subscription = null;
    await _socket?.sink.close();
    _socket = null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _segments.close();
    await _connections.close();
  }
}
