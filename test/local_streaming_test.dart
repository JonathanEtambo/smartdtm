import 'package:chbp_connect/core/config/environment.dart';
import 'package:chbp_connect/core/config/environment_providers.dart';
import 'package:chbp_connect/core/config/stream_config.dart';
import 'package:chbp_connect/features/video_player/live_playback_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('physical target resolves the real MediaMTX playlist', () {
    expect(
      LocalStreamSettings.resolve(LocalStreamingTarget.physicalDevice),
      StreamConfig.physicalDeviceHlsUrl,
    );
    expect(
      StreamConfig.physicalDeviceHlsUrl,
      'http://192.168.0.128:8888/live/TV/index.m3u8',
    );
  });
  test('emulator target remains available', () {
    expect(
      LocalStreamSettings.resolve(LocalStreamingTarget.androidEmulator),
      'http://10.0.2.2:8888/live/TV/index.m3u8',
    );
  });
  test('local environment resolves the physical phone URL', () {
    expect(
      StreamEnvironmentConfig.forEnvironment(AppEnvironment.local).liveHlsUrl,
      StreamConfig.physicalDeviceHlsUrl,
    );
  });
  test('Riverpod environment selection resolves local stream', () {
    final container = ProviderContainer(
      overrides: [environmentProvider.overrideWithValue(AppEnvironment.local)],
    );
    addTearDown(container.dispose);
    expect(
      container.read(liveStreamUrlProvider),
      StreamConfig.physicalDeviceHlsUrl,
    );
  });
  test('video URL is HLS playlist and web player URL is rejected', () {
    expect(
      StreamConfig.isHlsPlaylist(StreamConfig.physicalDeviceHlsUrl),
      isTrue,
    );
    expect(StreamConfig.isHlsPlaylist(StreamConfig.localWebPlayerUrl), isFalse);
  });
  test('state machine exposes loading and playing', () {
    final machine = LivePlaybackStateMachine()..start();
    expect(machine.status, MediaPlayerStatus.loading);
    machine.ready(playing: true);
    expect(machine.status, MediaPlayerStatus.playing);
  });
  test('state machine exposes offline', () {
    final machine = LivePlaybackStateMachine()..offline();
    expect(machine.status, MediaPlayerStatus.offline);
  });
  test('automatic retries are limited to three', () {
    final machine = LivePlaybackStateMachine();
    expect(machine.failed(), const Duration(seconds: 2));
    expect(machine.failed(), const Duration(seconds: 4));
    expect(machine.failed(), const Duration(seconds: 6));
    expect(machine.failed(), isNull);
    expect(machine.status, MediaPlayerStatus.error);
  });
  test('manual retry resets counter', () {
    final machine = LivePlaybackStateMachine();
    machine.failed();
    machine.failed();
    machine.reset();
    expect(machine.retryCount, 0);
    expect(machine.status, MediaPlayerStatus.initial);
  });
  test('stream tests do not perform network requests', () {
    expect(
      StreamConfig.isHlsPlaylist(
        'http://192.168.0.128:8888/live/TV/index.m3u8',
      ),
      isTrue,
    );
  });
}
