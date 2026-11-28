import '../domain/reciter.dart';

/// Reciters served as one file per surah (`SSS.mp3` under [Reciter.baseUrl])
/// rather than one per ayah — every entry is [Reciter.isGapless].
///
/// An ayah of these is a span inside its surah's file, so a reciter here is
/// only playable once its ayah timings have synced from the server (see
/// `RecitationTimingSync`); until then `ReciterRepositoryImpl` leaves it out of
/// every list. The timings are published under the same [Reciter.id] as here.
///
/// The first three are 101..103; later ones continue `EveryAyahReciters`' 1..40
/// from 41. So a new EveryAyah reciter must take the next id after the highest
/// here, never 41 — ids must not collide. An id is also the reciter's download
/// folder name and the saved "last reciter", so it must never change.
class GaplessReciters {
  const GaplessReciters._();

  /// Sheikh Abdur-Rashid Sufi — the reciter most readers come for, so the
  /// lists put him first (see `ReciterRepositoryImpl`).
  static const int sufiId = 103;

  /// Reciters the picker tags "New" and lists in their own section at the
  /// top — for the first 3 times a person opens it, then not again (see
  /// `ReciterPickerSheet`). To announce a later batch, put its ids here
  /// and bump that sheet's `_newViewsKey` so the count starts over.
  static const Set<int> newIds = {41, 42, 43, 44, 45, 46, 47, 48, 49, 50};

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
    Reciter(
      id: 41,
      name: 'Minshawi Murattal',
      baseUrl:
          'https://download.quranicaudio.com/quran/muhammad_siddeeq_al-minshaawee/',
      isGapless: true,
    ),
    Reciter(
      id: 42,
      name: 'Badr Al-Turki',
      baseUrl: 'https://download.quranicaudio.com/quran/badr_al_turki/mp3/',
      isGapless: true,
    ),
    Reciter(
      id: 43,
      name: "Tawfeeq As-Sawa'igh",
      baseUrl:
          'https://download.quranicaudio.com/quran/tawfeeq_bin_saeed-as-sawaaigh/',
      isGapless: true,
    ),
    Reciter(
      id: 44,
      name: 'Alijon Qari',
      baseUrl: 'https://download.quranicaudio.com/quran/alijon_qari/mp3/',
      isGapless: true,
    ),
    Reciter(
      id: 45,
      name: 'Ahmad Tahoun',
      baseUrl: 'https://download.quranicaudio.com/quran/ahmad_tahoun/mp3/',
      isGapless: true,
    ),
    Reciter(
      id: 46,
      name: 'Raad Al-Kurdi',
      baseUrl:
          'https://download.quranicaudio.com/quran/raad_mohammad_al_kurdi/mp3/',
      isGapless: true,
    ),
    Reciter(
      id: 47,
      name: 'Abdulrahman Al-Shahat',
      baseUrl:
          'https://download.quranicaudio.com/quran/abdulrahman_al_shahat/',
      isGapless: true,
    ),
    Reciter(
      id: 48,
      name: 'Bandar Baleela',
      baseUrl:
          'https://download.quranicaudio.com/quran/bandar_baleela/complete/',
      isGapless: true,
    ),
    Reciter(
      id: 49,
      name: 'Farman Shawani',
      baseUrl: 'https://download.quranicaudio.com/quran/farman_shawani/mp3/',
      isGapless: true,
    ),
    Reciter(
      id: 50,
      name: 'Peshawa Al-Kurdi',
      baseUrl:
          'https://download.quranicaudio.com/quran/peshawa_qadir_al-kurdi/mp3/',
      isGapless: true,
    ),
  ];
}
