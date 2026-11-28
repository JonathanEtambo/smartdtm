import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/subtitle_repository.dart';
import '../domain/subtitle_segment.dart';

class SubtitleController extends ChangeNotifier {
  SubtitleController(this.repository, this.preferences) {
    _segmentSubscription = repository.segments.listen(_onSegment);
    _connectionSubscription = repository.connections.listen((value) {
      connection = value;
      notifyListeners();
    });
  }
  static const languageKey = 'smartdtm.subtitle.language';
  final SubtitleRepository repository;
  final SharedPreferences preferences;
  late final StreamSubscription _segmentSubscription, _connectionSubscription;
  SubtitleConnectionState connection = SubtitleConnectionState.disconnected;
  SubtitleSegment? lastSegment;
  String? language;
  String? get text => language == null ? null : lastSegment?.textFor(language!);
  Future<void> connect(String channelId, String streamUrl) =>
      repository.start(channelId: channelId, streamUrl: streamUrl);
  Future<void> selectLanguage(String? value) async {
    language = value;
    if (value == null) {
      await preferences.remove(languageKey);
    } else {
      await preferences.setString(languageKey, value);
    }
    notifyListeners();
  }

  void restoreLanguage() {
    language = preferences.getString(languageKey);
    notifyListeners();
  }

  void _onSegment(SubtitleSegment value) {
    if (lastSegment == null || value.sequence > lastSegment!.sequence) {
      lastSegment = value;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _segmentSubscription.cancel();
    _connectionSubscription.cancel();
    repository.dispose();
    super.dispose();
  }
}
