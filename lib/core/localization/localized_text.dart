class LocalizedText {
  const LocalizedText(this.values);
  final Map<String, String> values;
  String resolve(String languageCode, {String fallbackLanguageCode = 'fr'}) {
    if (values[languageCode]?.isNotEmpty == true) {
      return values[languageCode]!;
    }
    if (values[fallbackLanguageCode]?.isNotEmpty == true) {
      return values[fallbackLanguageCode]!;
    }
    for (final value in values.values) {
      if (value.isNotEmpty) {
        return value;
      }
    }
    return '';
  }

  Iterable<String> get allValues => values.values;
}
