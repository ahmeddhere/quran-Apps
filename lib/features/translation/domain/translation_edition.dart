/// One translation of the Quran's meaning offered by the QuranEnc API.
///
/// [key] is QuranEnc's own stable identifier for the edition (e.g.
/// `english_saheeh`) — used both as the API path segment and as what this app
/// persists for the reader's choice, so it must round-trip untouched.
class TranslationEdition {
  /// QuranEnc edition key — the API path segment and the persisted choice.
  final String key;

  /// The edition's full title, e.g. "English Translation - Noor International
  /// Center".
  final String name;

  /// Human-readable language name for grouping in the picker, e.g. "English".
  final String language;

  /// ISO-639 language code from the API (`language_iso_code`), e.g. `en`.
  final String languageIso;

  /// Reading direction of the translation text — `'rtl'` for Urdu, Persian,
  /// etc., `'ltr'` otherwise. Drives the row's [Directionality].
  final String direction;

  /// Optional second line shown under [name] in the pickers, in the edition's
  /// own script (e.g. the Arabic title under an English one). When null the
  /// pickers show the language name instead.
  final String? subtitle;

  const TranslationEdition({
    required this.key,
    required this.name,
    required this.language,
    required this.languageIso,
    required this.direction,
    this.subtitle,
  });

  bool get isRtl => direction.toLowerCase() == 'rtl';

  Map<String, Object?> toJson() => {
    'key': key,
    'name': name,
    'language': language,
    'languageIso': languageIso,
    'direction': direction,
    if (subtitle != null) 'subtitle': subtitle,
  };

  factory TranslationEdition.fromJson(Map<String, Object?> json) =>
      TranslationEdition(
        key: json['key']! as String,
        name: json['name']! as String,
        language: json['language']! as String,
        languageIso: json['languageIso']! as String,
        direction: json['direction']! as String,
        subtitle: json['subtitle'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      other is TranslationEdition && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
