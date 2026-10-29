import '../domain/reciter.dart';

/// Reciters served as one file per surah (`SSS.mp3` under [Reciter.baseUrl])
/// rather than one per ayah — every entry is [Reciter.isGapless].
///
/// An ayah of these is a span inside its surah's file, so a reciter here is
/// only playable once its ayah timings have synced from the server (see
/// `RecitationTimingSync`); until then `ReciterRepositoryImpl` leaves it out of
/// every list. The timings are published under the same [Reciter.id] as here.
///
/// Ids start at 101, apart from `EveryAyahReciters`' 1..N, so that catalog can
/// grow without the two ever colliding — an id is also the reciter's download
/// folder name and the saved "last reciter", so it must never change.
class GaplessReciters {
  const GaplessReciters._();

  /// Sheikh Abdur-Rashid Sufi — the reciter most readers come for, so the
  /// lists put him first (see `ReciterRepositoryImpl`).
  static const int sufiId = 103;

  static const List<Reciter> all = [
    Reciter(
      id: 101,
      name: 'Abdullah Awad Al-Juhany',
      baseUrl:
          'https://download.quranicaudio.com/quran/abdullaah_3awwaad_al-juhaynee/',
      isGapless: true,
    ),
    Reciter(
      id: 102,
      name: 'Abdulaziz Az-Zahrani',
      baseUrl:
          'https://download.quranicaudio.com/quran/abdulaziz_bin_saleh_alzahrani/',
      isGapless: true,
    ),
    Reciter(
      id: sufiId,
      name: 'Abdur-Rashid Sufi',
      baseUrl: 'https://cdn.mp3quran.net/audio/abdulrasheed-sufi/r3/',
      isGapless: true,
    ),
  ];
}
