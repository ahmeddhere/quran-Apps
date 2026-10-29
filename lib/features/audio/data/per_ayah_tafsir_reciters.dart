import '../domain/tafsir_reciter.dart';
import 'tafsir_audio_config.dart';

/// A tafsir sheikh recorded one file per ayah — `SSSAAA.mp3`, 1:1 is
/// `001001.mp3` — rather than in long files an ayah is a span of.
///
/// The file *is* the ayah, so there are no timings to publish or sync: an
/// ayah is played from its file's start to its end (see
/// `TafsirPlaybackController`), and which ayahs exist is simply the Qur'an's.
class PerAyahTafsirReciter {
  final TafsirReciter reciter;

  /// The sheikh's folder beside Sheekh Ali's under the server's `/Tafsiir/`,
  /// and the name of his download folder on the phone.
  final String folder;

  const PerAyahTafsirReciter({required this.reciter, required this.folder});

  /// Where this sheikh's files are served from: [folder] next to the default
  /// tafsir folder, so a `TAFSIR_AUDIO_URL` override moves both together.
  TafsirAudioConfig get audioConfig =>
      TafsirAudioConfig(baseUrl: TafsirAudioConfig.dev.baseUrl.resolve(folder));

  /// The file holding [surah]:[ayah].
  static String fileNameFor(int surah, int ayah) =>
      '${surah.toString().padLeft(3, '0')}'
      '${ayah.toString().padLeft(3, '0')}.mp3';
}

/// The per-ayah tafsir sheikhs the app offers beside the timed ones.
///
/// Ids start at 201, clear of the timing service's (Sheekh Ali is 1), so a
/// sheikh published with timings later can never take one — an id is also the
/// saved choice, so it must never change.
class PerAyahTafsirReciters {
  const PerAyahTafsirReciters._();

  static const List<PerAyahTafsirReciter> all = [
    PerAyahTafsirReciter(
      reciter: TafsirReciter(id: 201, name: 'Sheekh Mohamed Dirir'),
      folder: 'sheikh_mohamed_dirir',
    ),
  ];
}
