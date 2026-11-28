import 'package:chbp_connect/core/config/tenant_config.dart';
import 'package:chbp_connect/core/localization/localized_text.dart';
import 'package:chbp_connect/features/replays/data/mock_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('white-label configuration exposes the three languages', () {
    expect(TenantConfig.appName, 'SmartDTM');
    expect(TenantConfig.defaultLanguage, 'fr');
    expect(TenantConfig.enabledLanguages, ['fr', 'en', 'ru']);
  });
  test('localized content resolves requested locale and French fallback', () {
    const value = LocalizedText({'fr': 'Bonjour', 'en': 'Hello'});
    expect(value.resolve('en'), 'Hello');
    expect(value.resolve('ru'), 'Bonjour');
    expect(const LocalizedText({'ru': 'Привет'}).resolve('de'), 'Привет');
    expect(const LocalizedText({}).resolve('de'), isEmpty);
  });
  test('mock catalogue has required multilingual volume', () {
    expect(replays.length, 12);
    expect(programs.length, 10);
    expect(categories.length, 6);
    for (final replay in replays) {
      for (final code in ['fr', 'en', 'ru']) {
        expect(replay.title.resolve(code), isNotEmpty);
        expect(replay.fullDescription.resolve(code), isNotEmpty);
      }
    }
  });
  test('search works in French, English and Russian', () {
    expect(
      searchReplays('technologie', 'fr').map((e) => e.id),
      contains('replay-2'),
    );
    expect(
      searchReplays('Technology', 'en').map((e) => e.id),
      contains('replay-2'),
    );
    expect(
      searchReplays('технологии', 'ru').map((e) => e.id),
      contains('replay-2'),
    );
  });
}
