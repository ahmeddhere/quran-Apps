import '../../audio/domain/ayah_position.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../domain/hifz_word.dart';

/// Where a Hifz lesson gets its ayahs and their words. Abstract so the
/// lesson flow can be tested without the Quran database.
abstract class HifzLessonSource {
  /// Every ayah from [from] to [to], inclusive, in order.
  List<AyahPosition> between(AyahPosition from, AyahPosition to);

  /// The ayah after [pos] in the Mushaf; null after the last one.
  AyahPosition? after(AyahPosition pos);

  /// [pos]'s words, numbered as the page's word boxes are.
  Future<List<HifzWord>> wordsOf(AyahPosition pos);
}

/// The words of a Hifz lesson's ayahs, numbered the way the Mushaf page's
/// word boxes are, so a word's result can be painted on the page itself.
class HifzBlockRepository implements HifzLessonSource {
  final QuranMetadataRepository metadata;

  const HifzBlockRepository(this.metadata);

  static final String _basmala = hifzLetters('بسم الله الرحمن الرحيم');

  @override
  List<AyahPosition> between(AyahPosition from, AyahPosition to) {
    final counts = {
      for (final s in metadata.getSurahs()) s.number: s.ayahCount,
    };
    return [
      for (var s = from.surah; s <= to.surah; s++)
        for (
          var a = s == from.surah ? from.ayah : 1;
          a <= (s == to.surah ? to.ayah : counts[s] ?? 0);
          a++
        )
          AyahPosition(s, a),
    ];
  }

  @override
  AyahPosition? after(AyahPosition pos) {
    final counts = {
      for (final s in metadata.getSurahs()) s.number: s.ayahCount,
    };
    if (pos.ayah < (counts[pos.surah] ?? 0)) {
      return AyahPosition(pos.surah, pos.ayah + 1);
    }
    if (counts.containsKey(pos.surah + 1)) {
      return AyahPosition(pos.surah + 1, 1);
    }
    return null;
  }

  /// [pos]'s words from `getAyahWords` — the same list the page's word boxes
  /// are numbered by — plus, on ayah 1 of every Surah but Al-Fatiha and
  /// At-Tawba, the basmala as optional words a reader may or may not recite
  /// (the Mushaf draws it as a header, not as words of the ayah).
  @override
  Future<List<HifzWord>> wordsOf(AyahPosition pos) async {
    final tokens = await metadata.getAyahWords(pos.surah, pos.ayah);
    final words = <HifzWord>[];
    if (pos.ayah == 1 && pos.surah != 1 && pos.surah != 9) {
      for (final b in const [
        'بِسْمِ',
        'اللَّهِ',
        'الرَّحْمَـٰنِ',
        'الرَّحِيمِ',
      ]) {
        words.add(
          HifzWord(
            index: words.length,
            display: b,
            letters: hifzLetters(b),
            surah: pos.surah,
            ayah: pos.ayah,
            optional: true,
          ),
        );
      }
    }
    for (var i = 0; i < tokens.length; i++) {
      final letters = hifzLetters(tokens[i]);
      if (letters.isEmpty) continue;
      words.add(
        HifzWord(
          index: words.length,
          display: tokens[i],
          letters: letters,
          surah: pos.surah,
          ayah: pos.ayah,
          position: i + 1,
        ),
      );
    }
    return words;
  }

  /// Splits stored ayah texts (as in the `quran_text` table) into words.
  /// Waqf marks (ۚ ۖ ۗ …) are stored as tokens of their own and are dropped;
  /// the basmala the table prepends to ayah 1 of every Surah but Al-Fatiha
  /// and At-Tawba is marked optional. Used by the tests' fixtures.
  static List<HifzWord> wordsFromRows(int surah, List<(int, String)> ayahs) {
    final words = <HifzWord>[];
    for (final (ayah, text) in ayahs) {
      final start = words.length;
      for (final token in text.split(RegExp(r'\s+'))) {
        final letters = hifzLetters(token);
        if (letters.isEmpty) continue;
        words.add(
          HifzWord(
            index: words.length,
            display: token,
            letters: letters,
            surah: surah,
            ayah: ayah,
          ),
        );
      }
      final hasBasmala =
          ayah == 1 &&
          surah != 1 &&
          surah != 9 &&
          words.length - start >= 4 &&
          words.sublist(start, start + 4).map((w) => w.letters).join() ==
              _basmala;
      if (hasBasmala) {
        for (var k = start; k < start + 4; k++) {
          final w = words[k];
          words[k] = HifzWord(
            index: w.index,
            display: w.display,
            letters: w.letters,
            surah: w.surah,
            ayah: w.ayah,
            optional: true,
          );
        }
      }
    }
    return words;
  }
}
