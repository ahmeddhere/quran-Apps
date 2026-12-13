import '../domain/reciter.dart';
import 'audio_catalog.dart';

/// Reciters served as one file per surah (`SSS.mp3` under [Reciter.baseUrl])
/// rather than one per ayah — every entry is [Reciter.isGapless].
///
/// An ayah of these is a span inside its surah's file, so a reciter here is
/// only playable once its ayah timings have synced from the server (see
/// `RecitationTimingSync`); until then `ReciterRepositoryImpl` leaves it out of
/// every list. The timings are published under the same [Reciter.id] as here.
///
/// Every one has both: [Reciter.baseUrl] (MP3) and [Reciter.opusBaseUrl]
/// (Opus), which is played first wherever the player can (see
/// `surahAudioFormatFor`). Each Opus set was checked file by file for all 114
/// surahs and has the MP3's durations, so the same timings fit it (Bandar
/// Baleela's is `complete/opus/`; his `opus/` folder has gaps). [Reciter.databaseName]
/// is the quran.app timing database for the same files, where one exists.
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
  /// `ReciterPickerSheet`). A later batch is announced from the server's
  /// audio catalog (`"new": true`); the sheet's count starts over for it.
  static Set<int> get newIds => AudioCatalog.current.newQuranIds;

  /// [newIds] in this build, before any audio catalog from the server.
  static const Set<int> bundledNewIds = {
    41, 42, 43, 44, 45, 46, 47, 48, 49, 50, //
  };

  /// The gapless reciters on offer: [bundled], plus any the server's audio
  /// catalog adds or hides (see `AudioCatalog`).
  static List<Reciter> get all => AudioCatalog.current.gapless;

  /// The reciters this build ships with — the catalog's offline fallback.
  static const List<Reciter> bundled = [
    Reciter(
      id: 101,
      name: 'Abdullah Awad Al-Juhany',
      baseUrl:
          'https://download.quranicaudio.com/quran/abdullaah_3awwaad_al-juhaynee/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/abdullaah_3awwaad_al-juhaynee/opus/',
      databaseName: 'abdullah_juhany',
    ),
    Reciter(
      id: 102,
      name: 'Abdulaziz Az-Zahrani',
      baseUrl:
          'https://download.quranicaudio.com/quran/abdulaziz_bin_saleh_alzahrani/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/abdulaziz_bin_saleh_alzahrani/opus/',
      databaseName: 'abdulaziz_zahrani',
    ),
    Reciter(
      id: sufiId,
      name: 'Abdur-Rashid Sufi',
      baseUrl: 'https://cdn.mp3quran.net/audio/abdulrasheed-sufi/r3/',
      isGapless: true,
      opusBaseUrl: 'https://cdn.mp3quran.net/audio/abdulrasheed-sufi/r3/',
    ),
    Reciter(
      id: 41,
      name: 'Minshawi Murattal',
      baseUrl:
          'https://download.quranicaudio.com/quran/muhammad_siddeeq_al-minshaawee/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/muhammad_siddeeq_al-minshaawee/opus/',
      databaseName: 'minshawi_murattal',
    ),
    Reciter(
      id: 42,
      name: 'Badr Al-Turki',
      baseUrl: 'https://download.quranicaudio.com/quran/badr_al_turki/mp3/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/badr_al_turki/opus/',
      databaseName: 'badr_al_turki',
    ),
    Reciter(
      id: 43,
      name: "Tawfeeq As-Sawa'igh",
      baseUrl:
          'https://download.quranicaudio.com/quran/tawfeeq_bin_saeed-as-sawaaigh/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/tawfeeq_bin_saeed-as-sawaaigh/opus/',
    ),
    Reciter(
      id: 44,
      name: 'Alijon Qari',
      baseUrl: 'https://download.quranicaudio.com/quran/alijon_qari/mp3/',
      isGapless: true,
      opusBaseUrl: 'https://download.quranicaudio.com/quran/alijon_qari/opus/',
      databaseName: 'alijon_qari',
    ),
    Reciter(
      id: 45,
      name: 'Ahmad Tahoun',
      baseUrl: 'https://download.quranicaudio.com/quran/ahmad_tahoun/mp3/',
      isGapless: true,
      opusBaseUrl: 'https://download.quranicaudio.com/quran/ahmad_tahoun/opus/',
      databaseName: 'ahmad_tahoun',
    ),
    Reciter(
      id: 46,
      name: 'Raad Al-Kurdi',
      baseUrl:
          'https://download.quranicaudio.com/quran/raad_mohammad_al_kurdi/mp3/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/raad_mohammad_al_kurdi/opus/',
      databaseName: 'raad_al_kurdi',
    ),
    Reciter(
      id: 47,
      name: 'Abdulrahman Al-Shahat',
      baseUrl: 'https://download.quranicaudio.com/quran/abdulrahman_al_shahat/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/abdulrahman_al_shahat/opus/',
    ),
    Reciter(
      id: 48,
      name: 'Bandar Baleela',
      baseUrl:
          'https://download.quranicaudio.com/quran/bandar_baleela/complete/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/bandar_baleela/complete/opus/',
    ),
    Reciter(
      id: 49,
      name: 'Farman Shawani',
      baseUrl: 'https://download.quranicaudio.com/quran/farman_shawani/mp3/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/farman_shawani/opus/',
      databaseName: 'farman_shawani',
    ),
    Reciter(
      id: 50,
      name: 'Peshawa Al-Kurdi',
      baseUrl:
          'https://download.quranicaudio.com/quran/peshawa_qadir_al-kurdi/mp3/',
      isGapless: true,
      opusBaseUrl:
          'https://download.quranicaudio.com/quran/peshawa_qadir_al-kurdi/opus/',
      databaseName: 'peshawa_qadir_al-kurdi',
    ),
  ];
}
