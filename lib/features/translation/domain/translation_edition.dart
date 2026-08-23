/// A translation of the Quran's meaning that the reader can choose to see
/// referenced by name in translation settings.
///
/// [key] is this app's own stable identifier for the edition — used to
/// persist the reader's choice — and must never be reassigned once shipped.
class TranslationEdition {
  final String key;
  final String name;
  final String language;

  const TranslationEdition({
    required this.key,
    required this.name,
    required this.language,
  });

  @override
  bool operator ==(Object other) =>
      other is TranslationEdition && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
