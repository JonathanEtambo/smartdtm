import 'dart:io';

import 'package:chbp_connect/app/app.dart';
import 'package:chbp_connect/core/storage/preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> launchShell(WidgetTester tester, {String language = 'fr'}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({
    'smartdtm.onboarded': true,
    'smartdtm.language': language,
    'smartdtm.theme': 'system',
  });
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const ChbpApp(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 2300));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('navigation exposes five labelled destinations', (
    tester,
  ) async {
    await launchShell(tester);
    final bar = tester.widget<NavigationBar>(
      find.byKey(const Key('main-icon-navigation')),
    );
    expect(bar.labelBehavior, NavigationDestinationLabelBehavior.alwaysShow);
    expect(bar.destinations, hasLength(5));
    for (final item in bar.destinations.cast<NavigationDestination>()) {
      expect(item.label, isNotEmpty);
      expect(item.tooltip, item.label);
    }
  });

  testWidgets('each main icon changes selected navigation state', (
    tester,
  ) async {
    await launchShell(tester);
    for (var destination = 0; destination < 5; destination++) {
      await tester.tap(find.byType(NavigationDestination).at(destination));
      await tester.pump(const Duration(milliseconds: 300));
      final bar = tester.widget<NavigationBar>(
        find.byKey(const Key('main-icon-navigation')),
      );
      expect(bar.selectedIndex, destination);
      expect(tester.takeException(), isNull);
    }
  });

  for (final language in const ['fr', 'en', 'ru']) {
    testWidgets('$language screens have no overflow', (tester) async {
      await launchShell(tester, language: language);
      for (var destination = 1; destination < 5; destination++) {
        await tester.tap(find.byType(NavigationDestination).at(destination));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
      }
    });
  }

  test('fullscreen route reuses controller and restores orientation', () {
    final source = File(
      'lib/features/video_player/fullscreen_video_page.dart',
    ).readAsStringSync();
    expect(source, contains('required this.controller'));
    expect(source, isNot(contains('VideoPlayerController.networkUrl')));
    expect(source, contains('Icons.fullscreen_exit_rounded'));
    expect(source, contains('DeviceOrientation.landscapeLeft'));
    expect(source, contains('DeviceOrientation.portraitUp'));
    expect(source, contains('SystemUiMode.immersiveSticky'));
    expect(source, contains('SystemUiMode.edgeToEdge'));
    expect(source, contains('PopScope'));
  });

  test('normal player has fullscreen, 16:9 and one network factory', () {
    final source = File(
      'lib/features/video_player/common_video_player.dart',
    ).readAsStringSync();
    expect(source, contains('Icons.fullscreen_rounded'));
    expect(source, contains("key: const Key('fullscreen-button')"));
    expect(source, contains('aspectRatio: 16 / 9'));
    expect('VideoPlayerController.networkUrl'.allMatches(source), hasLength(1));
    expect(source, contains('controller: activeController'));
  });
}
