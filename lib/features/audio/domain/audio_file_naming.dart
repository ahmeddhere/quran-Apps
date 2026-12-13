/// Filename convention and recitation-opener rules for EveryAyah/data.
///
/// Every gapped reciter in this app is served from EveryAyah's `/data/`
/// folder (see `EveryAyahReciters`), which names one file per ayah as
/// `SSSAAA.<ext>` — surah then ayah number, each zero-padded to three
/// digits. This class has no dependency on Flutter or I/O so it can be used
/// by both a future download manager and a future playback controller
/// without either pulling the other in.
class AudioFileNaming {
  const AudioFileNaming._();

  /// EveryAyah's per-ayah filename: surah and ayah, each padded to three
  /// digits, e.g. `fileNameFor(1, 1, 'mp3')` => `001001.mp3`.
  static String fileNameFor(int surah, int ayah, String extension) {
    final surahPart = surah.toString().padLeft(3, '0');
    final ayahPart = ayah.toString().padLeft(3, '0');
    return '$surahPart$ayahPart.$extension';
  }

  /// A gapless reciter's per-surah filename: the surah number padded to
  /// three digits, e.g. `surahFileNameFor(1, 'mp3')` => `001.mp3` — the
  /// name quranicaudio.com and mp3quran.net both serve a whole surah under,
  /// and the name it is saved under on this device.
  static String surahFileNameFor(int surah, String extension) =>
      '${surah.toString().padLeft(3, '0')}.$extension';

  /// Whether ayah 1 of [surah] must be preceded by Bismillah.
  ///
  /// True for every surah's opening ayah except Surah 9 (At-Tawbah), which
  /// the Qur'an itself opens without Bismillah — see [requiresIstiadhah] for
  /// what plays there instead. False for every ayah after the first: this is
  /// a pure function of [surah] and [ayah], so asking about the same ayah
  /// twice (e.g. during repeat playback) always answers the same way rather
  /// than firing once and going quiet on the next call — it is the playback
  /// layer's job to actually play the clip once per listening session, not
  /// this utility's.
  static bool requiresBasmallah(int surah, int ayah) {
    if (ayah != 1) return false;
    return surah != 9;
  }

  /// Whether ayah 1 of [surah] should be preceded by the isti'adhah
  /// ("A'udhu billahi...") in place of Bismillah — Surah 9's case, since its
  /// opening carries no Bismillah of its own.
  static bool requiresIstiadhah(int surah, int ayah) {
    return surah == 9 && ayah == 1;
  }
}

/// Audio file extensions this app saves recitation under, in the order a
/// file is looked for: `.opus` first, then `.mp3`, so a surah downloaded as
/// MP3 before Opus support still plays.
const List<String> allowedExtensions = ['opus', 'mp3'];
