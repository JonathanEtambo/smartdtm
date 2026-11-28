import 'package:chbp_connect/features/subtitles/domain/subtitle_segment.dart';
import 'package:chbp_connect/features/subtitles/presentation/subtitle_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('SubtitleSegment parses nullable FR EN RU texts safely', () {
    final segment = SubtitleSegment.fromJson({
      'channel_id': 'rtnc',
      'sequence': 157,
      'start_ms': 152400,
      'end_ms': 156800,
      'source_language': 'fr',
      'texts': {'fr': 'Bonsoir', 'en': null, 'ru': 'Добрый вечер'},
    });
    expect(segment.textFor('fr'), 'Bonsoir');
    expect(segment.textFor('en'), 'Bonsoir');
    expect(segment.textFor('ru'), 'Добрый вечер');
  });
  test('SubtitleSegment tolerates absent optional fields', () {
    final segment = SubtitleSegment.fromJson(const {});
    expect(segment.sequence, 0);
    expect(segment.textFor('fr'), isNull);
  });
  testWidgets('SubtitleOverlay hides absent text and renders text', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SubtitleOverlay(text: null)),
    );
    expect(find.text('Bonsoir'), findsNothing);
    await tester.pumpWidget(
      const MaterialApp(home: SubtitleOverlay(text: 'Bonsoir')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bonsoir'), findsOneWidget);
  });
}
