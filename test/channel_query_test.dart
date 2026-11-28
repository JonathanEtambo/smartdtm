import 'package:chbp_connect/features/channels/domain/channel.dart';
import 'package:chbp_connect/features/channels/domain/channel_query.dart';
import 'package:flutter_test/flutter_test.dart';

const channels = [
  Channel(
    id: 1,
    name: 'CHBP Congo News',
    slug: 'chbp',
    streamUrl: 'https://example.com/a.m3u8',
    status: 'online',
    countryCode: 'CD',
    language: 'fr',
    categoryName: 'News',
  ),
  Channel(
    id: -2,
    name: 'World Music',
    slug: 'world',
    streamUrl: 'https://example.com/b.m3u8',
    status: 'offline',
    countryCode: 'INT',
    language: 'en',
    categoryName: 'Music',
  ),
];
void main() {
  test('search is case insensitive across metadata', () {
    expect(const ChannelQuery(text: 'congo').apply(channels).single.id, 1);
    expect(const ChannelQuery(text: 'ENGLISH').apply(channels), isEmpty);
    expect(const ChannelQuery(text: 'news').apply(channels).single.id, 1);
  });
  test('region category language and text combine', () {
    final result = const ChannelQuery(
      text: 'chbp',
      region: ChannelRegion.congo,
      category: 'NEWS',
      language: 'FR',
    ).apply(channels);
    expect(result.single.id, 1);
    expect(
      const ChannelQuery(
        region: ChannelRegion.international,
      ).apply(channels).single.id,
      -2,
    );
  });
  test('no result and offline channels are safe', () {
    expect(const ChannelQuery(text: 'missing').apply(channels), isEmpty);
    expect(
      const ChannelQuery(text: 'world').apply(channels).single.isLive,
      isFalse,
    );
  });
}
