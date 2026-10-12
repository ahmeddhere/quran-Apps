import 'package:quran_app/features/quran/domain/ayah.dart';
import 'package:quran_app/features/quran/domain/hizb.dart';
import 'package:quran_app/features/quran/domain/jalad.dart';
import 'package:quran_app/features/quran/domain/juz.dart';
import 'package:quran_app/features/quran/domain/maqra.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/domain/quran_page.dart';
import 'package:quran_app/features/quran/domain/surah.dart';

/// [QuranMetadataRepository] backed by fixed, caller-supplied lists.
///
/// [surahs] is the one list every caller needs — to know where one surah's
/// ayahs end and the next's begin. [pages] and [juzList] are optional, for
/// callers that also need page or Juz' boundaries (e.g. [DownloadRange]);
/// left empty, [getPage], [pageForAyah] and [getJuzList] simply have nothing
/// to answer with and throw, the same as every other member no caller here
/// has needed faked out yet.
class FakeQuranMetadataRepository implements QuranMetadataRepository {
  final List<Surah> surahs;
  final List<QuranPage> pages;
  final List<Juz> juzList;

  const FakeQuranMetadataRepository(
    this.surahs, {
    this.pages = const [],
    this.juzList = const [],
  });

  @override
  List<Surah> getSurahs() => surahs;

  @override
  Future<void> load() async {}

  @override
  List<QuranPage> getPages() => pages;

  @override
  List<Juz> getJuzList() => juzList;

  @override
  List<Maqra> getMaqraList() => throw UnimplementedError();

  @override
  List<Hizb> getHizbList() => throw UnimplementedError();

  @override
  List<Maqra> getMaqraForJuz(int juzNumber) => throw UnimplementedError();

  @override
  List<Jalad> getJaladList() => throw UnimplementedError();

  @override
  Jalad? getJalad(int number) => throw UnimplementedError();

  @override
  Maqra? maqraForPage(int pageNumber) => throw UnimplementedError();

  @override
  QuranPage getPage(int pageNumber) {
    for (final page in pages) {
      if (page.pageNumber == pageNumber) return page;
    }
    throw UnimplementedError('no fake page $pageNumber');
  }

  @override
  Surah getSurahForPage(int pageNumber) {
    final surahId = getPage(pageNumber).startSurahId;
    return surahs.firstWhere(
      (s) => s.number == surahId,
      orElse: () => throw UnimplementedError('no fake surah $surahId'),
    );
  }

  @override
  int pageForAyah(int surahId, int ayahNumber) {
    QuranPage? match;
    for (final page in pages) {
      final isAtOrBefore =
          page.startSurahId < surahId ||
          (page.startSurahId == surahId && page.startAyahNumber <= ayahNumber);
      if (isAtOrBefore) match = page;
    }
    if (match == null) {
      throw UnimplementedError('no fake page for $surahId:$ayahNumber');
    }
    return match.pageNumber;
  }

  @override
  Future<List<Ayah>> searchAyahs(String query, {int limit = 50}) =>
      throw UnimplementedError();

  @override
  Future<Ayah> getAyah(int surahId, int ayahNumber) =>
      throw UnimplementedError();

  @override
  Future<List<Ayah>> getSurahAyahs(int surahId) => throw UnimplementedError();

  @override
  Future<List<String>> getAyahWords(int surahId, int ayahNumber) =>
      throw UnimplementedError();
}
