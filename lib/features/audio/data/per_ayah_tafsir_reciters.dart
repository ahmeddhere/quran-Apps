import '../domain/tafsir_reciter.dart';
import 'audio_catalog.dart';
import 'tafsir_audio_config.dart';

/// A tafsir sheikh recorded one file per ayah — `SSSAAA.mp3`, 1:1 is
/// `001001.mp3` — rather than in long files an ayah is a span of.
///
/// The file *is* the ayah, so there are no timings to publish or sync: an
/// ayah is played from its file's start to its end (see
/// `TafsirPlaybackController`), and which ayahs exist is simply the Qur'an's.
class PerAyahTafsirReciter {
  final TafsirReciter reciter;

  /// The named folder this sheikh's downloads sat in on the phone before
  /// folders were named by id — read once at launch, to move them, and never
  /// requested from the server. Null for a sheikh who never had one (every
  /// sheikh added from the server's audio catalog).
  final String? legacyFolder;

  /// The id this sheikh had before ids were made sequential (201–206). A
  /// saved choice holding it is moved to [reciter]'s id at launch. Null when
  /// he never had another.
  final int? legacyId;

  const PerAyahTafsirReciter({
    required this.reciter,
    this.legacyFolder,
    this.legacyId,
  });

  /// The sheikh's folder, on the server under `/Tafsiir/` and on the phone
  /// under `tafsir_per_ayah/`: his id, e.g. `3`.
  String get folder => '${reciter.id}';

  /// Where this sheikh's files are served from: `/Tafsiir/<id>` next to the
  /// default tafsir folder (`/Tafsiir/1`), so a `TAFSIR_AUDIO_URL` override
  /// moves them all together.
  TafsirAudioConfig get audioConfig =>
      TafsirAudioConfig(baseUrl: TafsirAudioConfig.dev.baseUrl.resolve(folder));

  /// The file holding [surah]:[ayah].
  static String fileNameFor(int surah, int ayah) =>
      '${surah.toString().padLeft(3, '0')}'
      '${ayah.toString().padLeft(3, '0')}.mp3';
}

/// The per-ayah tafsir sheikhs the app offers beside the timed ones.
///
/// Tafsiir Sheikh ids run in one sequence: Sheekh Abdiqani (timed, from the
/// timing service) is 1, these follow from 2. The id is the server folder
/// (`/Tafsiir/<id>/`) and the saved choice, so once given it never changes;
/// a sheikh added later — timed or per-ayah — takes the next free number (9;
/// 8 is in `TimedTafsirReciters`), in the server's audio catalog.
class PerAyahTafsirReciters {
  const PerAyahTafsirReciters._();

  /// The sheikhs on offer: [bundled], plus any the server's audio catalog
  /// adds or hides (see `AudioCatalog`).
  static List<PerAyahTafsirReciter> get all =>
      AudioCatalog.current.perAyahTafsir;

  /// The sheikhs this build ships with — the catalog's offline fallback.
  static const List<PerAyahTafsirReciter> bundled = [
    PerAyahTafsirReciter(
      reciter: TafsirReciter(id: 2, name: 'Sheekh Mohamed Dirir'),
      legacyFolder: 'sheikh_mohamed_dirir',
      legacyId: 201,
    ),
    PerAyahTafsirReciter(
      reciter: TafsirReciter(id: 3, name: 'Sheekh Umar Faruq'),
      legacyFolder: 'sh_umar_faruq',
      legacyId: 202,
    ),
    PerAyahTafsirReciter(
      reciter: TafsirReciter(id: 4, name: 'Sheekh Hassan Gaab'),
      legacyFolder: 'sh_hassan_gaab',
      legacyId: 203,
    ),
    PerAyahTafsirReciter(
      reciter: TafsirReciter(id: 5, name: 'Sheekh Mohamed Abdi Umal'),
      legacyFolder: 'sh_mohamed_abdi_umal',
      legacyId: 204,
    ),
    PerAyahTafsirReciter(
      reciter: TafsirReciter(id: 6, name: 'Sheekh Mohamed Moallim Hassan'),
      legacyFolder: 'sh_mohamed_moallim_hassan',
      legacyId: 205,
    ),
    PerAyahTafsirReciter(
      reciter: TafsirReciter(id: 7, name: 'Sheekh Nuur Ali Jama'),
      legacyFolder: 'sh_nuur_ali_jama',
      legacyId: 206,
    ),
  ];

  /// The current id for a saved choice that may still hold an old one
  /// (201–206); any other id comes back unchanged.
  static int currentIdFor(int savedId) {
    for (final sheikh in all) {
      if (sheikh.legacyId == savedId) return sheikh.reciter.id;
    }
    return savedId;
  }
}
