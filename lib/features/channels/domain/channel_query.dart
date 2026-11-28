import 'channel.dart';

enum ChannelRegion { all, congo, international }

class ChannelQuery {
  const ChannelQuery({
    this.text = '',
    this.region = ChannelRegion.all,
    this.category,
    this.language,
  });
  final String text;
  final ChannelRegion region;
  final String? category, language;

  List<Channel> apply(Iterable<Channel> source) {
    final needle = _normalize(text);
    return source
        .where((channel) {
          if (region == ChannelRegion.congo && channel.countryCode != 'CD') {
            return false;
          }
          if (region == ChannelRegion.international &&
              (channel.countryCode == null || channel.countryCode == 'CD')) {
            return false;
          }
          if (category != null &&
              _normalize(channel.categoryName ?? channel.category ?? '') !=
                  _normalize(category!)) {
            return false;
          }
          if (language != null &&
              _normalize(channel.language ?? '') != _normalize(language!)) {
            return false;
          }
          if (needle.isEmpty) return true;
          return [
            channel.name,
            channel.countryCode,
            channel.language,
            channel.category,
            channel.categoryName,
          ].whereType<String>().any(
            (value) => _normalize(value).contains(needle),
          );
        })
        .toList(growable: false);
  }

  static String _normalize(String value) => value.toLowerCase().replaceAll(
    RegExp(r'[^a-z0-9à-ÿа-я]+', caseSensitive: false),
    '',
  );
}
