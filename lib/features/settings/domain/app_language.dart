/// The languages the app's interface can be shown in, chosen under Settings →
/// Language.
///
/// Only the interface: the Qur'an, Hadith, Tafsiir and every other religious
/// text are shown exactly as stored, whatever this is set to.
enum AppLanguage {
  somali('so', 'Soomaali'),
  arabic('ar', 'العربية'),
  english('en', 'English');

  const AppLanguage(this.code, this.nativeName);

  /// ISO 639-1 code — both the `Locale` it maps to and the stored value, so
  /// it must stay stable or existing installs lose their choice on upgrade.
  final String code;

  /// The language's name in itself, shown the same whatever the interface
  /// language is — so a reader can always find their own in the list.
  final String nativeName;

  /// The language stored as [code], or null for a value this build does not
  /// know (nothing stored yet, or a language since removed).
  static AppLanguage? fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }
}
