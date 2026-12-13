import '../domain/tafsir_reciter.dart';
import 'audio_catalog.dart';
import 'tafsir_audio_config.dart';
import 'tafsir_timing_table.dart';

/// A tafsir sheikh recorded in numbered lessons (`1.opus`, `2.opus`, …), each
/// explaining many ayahs, whose timings are published as one set — see
/// `TafsirSetSync`.
///
/// Sheekh Abdiqani is timed too, but is not one of these: his timings ship in
/// the app and are published file by file (`TafsirTimingSync`).
class TimedTafsirReciter {
  final TafsirReciter reciter;

  /// The average size of one lesson, for estimating a download.
  final int approxLessonBytes;

  const TimedTafsirReciter({
    required this.reciter,
    required this.approxLessonBytes,
  });

  /// His folder on the server under `/Tafsiir/` and on the phone under
  /// `tafsir_timed/`: his id.
  String get folder => '${reciter.id}';

  TafsirAudioConfig get audioConfig =>
      TafsirAudioConfig(baseUrl: TafsirAudioConfig.dev.baseUrl.resolve(folder));

  static String fileNameFor(String lesson) => '$lesson.opus';
}

/// The sheikhs of [TimedTafsirReciter]'s kind. Ids share one sequence with
/// `PerAyahTafsirReciters`; the next free one is 9.
class TimedTafsirReciters {
  const TimedTafsirReciters._();

  /// The sheikhs on offer: [bundled], plus any the server's audio catalog
  /// adds or hides (see `AudioCatalog`).
  static List<TimedTafsirReciter> get all => AudioCatalog.current.timedTafsir;

  /// The sheikhs this build ships with — the catalog's offline fallback.
  static const List<TimedTafsirReciter> bundled = [
    TimedTafsirReciter(
      reciter: TafsirReciter(
        id: TafsirReciterTable.aliMohamedSalahId,
        name: TafsirReciterTable.aliMohamedSalahName,
      ),
      approxLessonBytes: 13 * 1000 * 1000,
    ),
  ];
}
