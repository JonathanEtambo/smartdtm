class M3uEntry {
  const M3uEntry({
    required this.name,
    required this.url,
    this.tvgId,
    this.tvgName,
    this.logoUrl,
    this.groupTitle,
  });
  final String name, url;
  final String? tvgId, tvgName, logoUrl, groupTitle;
}

class M3uParser {
  const M3uParser();
  List<M3uEntry> parse(String input) {
    final lines = input.split(RegExp(r'\r?\n'));
    if (lines.isEmpty || lines.first.trim() != '#EXTM3U') return const [];
    final result = <M3uEntry>[];
    Map<String, String>? metadata;
    for (final raw in lines.skip(1)) {
      final line = raw.trim();
      if (line.startsWith('#EXTINF:')) {
        metadata = _metadata(line);
      } else if (line.isNotEmpty && !line.startsWith('#') && metadata != null) {
        final name = metadata['name']?.trim() ?? '';
        if (name.isNotEmpty) {
          result.add(
            M3uEntry(
              name: name,
              url: line,
              tvgId: metadata['tvg-id'],
              tvgName: metadata['tvg-name'],
              logoUrl: metadata['tvg-logo'],
              groupTitle: metadata['group-title'],
            ),
          );
        }
        metadata = null;
      }
    }
    return result;
  }

  Map<String, String> _metadata(String line) {
    final comma = line.indexOf(',');
    final attributes = comma < 0 ? line : line.substring(0, comma);
    final result = <String, String>{
      'name': comma < 0 ? '' : line.substring(comma + 1),
    };
    for (final match in RegExp(
      r'''([\w-]+)=(?:"([^"]*)"|'([^']*)'|([^\s,]+))''',
    ).allMatches(attributes)) {
      result[match.group(1)!] =
          match.group(2) ?? match.group(3) ?? match.group(4) ?? '';
    }
    return result;
  }
}
