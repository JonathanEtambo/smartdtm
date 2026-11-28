import 'package:chbp_connect/features/channels/domain/channel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses an external public channel', () {
    final channel = Channel.fromJson({
      'id': 10,
      'name': 'Example TV',
      'slug': 'example-tv',
      'stream_url': 'https://cdn.example.com/live/index.m3u8',
      'status': 'online',
      'source_type': 'external_public',
      'country_code': 'cd',
      'language': 'fr',
      'category': 'news',
      'category_name': 'Actualités',
      'is_featured': 1,
    });
    expect(channel.sourceType, 'external_public');
    expect(channel.countryCode, 'CD');
    expect(channel.category, 'news');
    expect(channel.isFeatured, isTrue);
    expect(channel.isLive, isTrue);
  });

  test('offline channel never opens as live', () {
    final channel = Channel.fromJson({
      'id': 2,
      'name': 'TV',
      'slug': 'tv',
      'stream_url': 'https://cdn.example.com/live.m3u8',
      'status': 'offline',
    });
    expect(channel.isLive, isFalse);
  });

  test('multichannel metadata survives cache serialization', () {
    final original = Channel.fromJson({
      'id': 3,
      'name': 'TV',
      'slug': 'tv',
      'stream_url': 'https://cdn.example.com/live.m3u8',
      'status': 'online',
      'source_type': 'partner',
      'country_code': 'US',
    });
    final cached = Channel.fromJson(original.toJson());
    expect(cached.sourceType, 'partner');
    expect(cached.countryCode, 'US');
  });
}
