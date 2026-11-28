import 'package:sqflite/sqflite.dart';

import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import '../domain/hadith_grade_record.dart';
import '../domain/hadith_scholarly.dart';
import 'hadith_search_index.dart';

/// Reads the Nine Books from the bundled database — see `HadithDatabase`
/// and `tool/build_hadith_db_books9.py`, which builds every `hadith*` table
/// from the Books9 edition.
class HadithDatabaseDataSource {
  final Database _db;

  /// Where search reads its normalized text — built on the phone, see
  /// [HadithSearchIndex].
  final HadithSearchIndex _search;

  HadithDatabaseDataSource(this._db, {HadithSearchIndex? searchIndex})
    : _search = searchIndex ?? HadithSearchIndex(_db);

  /// Starts building the search index now, so the first search finds it
  /// ready.
  void warmSearch() {
    _search.database().ignore();
  }

  Future<List<HadithBook>> getBooks() async {
    final rows = await _db.query('hadith_books', orderBy: 'sort_order ASC');
    return rows.map(_bookFromRow).toList(growable: false);
  }

  Future<List<HadithChapter>> getChapters(int bookId) async {
    final rows = await _db.query(
      'hadith_chapters',
      where: 'book_id = ?',
      whereArgs: [bookId],
      // Page order, not chapter_number: an introduction is numbered 0 and
      // Nasa'i's "35b" shares 35 — see `tool/build_hadith_db.py`.
      orderBy: 'id ASC',
    );
    return rows.map(_chapterFromRow).toList(growable: false);
  }

  Future<List<HadithBaab>> getBaabs(int chapterId) async {
    final rows = await _db.query(
      'hadith_baabs',
      where: 'chapter_id = ?',
      whereArgs: [chapterId],
      orderBy: 'id ASC',
    );
    return rows.map(_baabFromRow).toList(growable: false);
  }

  Future<List<Hadith>> getHadiths(int chapterId) async {
    final rows = await _db.query(
      'hadith',
      where: 'chapter_id = ?',
      whereArgs: [chapterId],
      orderBy: 'id ASC',
    );
    return rows.map(_hadithFromRow).toList(growable: false);
  }

  /// Every hadith of [bookId], across all its chapters, in reading order —
  /// what the detail reader swipes through so finishing one chapter flows
  /// straight into the next rather than stopping at its last hadith. `id`
  /// ordering already matches chapter order: `tool/build_hadith_db.py`
  /// inserts chapters (in `chapter_number` order) and their hadiths
  /// sequentially, so row id is a stable proxy for reading position.
  Future<List<Hadith>> getHadithsForBook(int bookId) async {
    final rows = await _db.query(
      'hadith',
      where: 'book_id = ?',
      whereArgs: [bookId],
      orderBy: 'id ASC',
    );
    return rows.map(_hadithFromRow).toList(growable: false);
  }

  Future<Hadith?> getHadith(int id) async {
    final rows = await _db.query('hadith', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : _hadithFromRow(rows.first);
  }

  /// See [HadithRepository.getDailyHadith]. "Short" is the matn — the
  /// Arabic text past its sanad — [_dailyMatnMinLength] to [_dailyMatnMaxLength] characters,
  /// so the reminder reads as a quote rather than a page; the sanad's own
  /// length is subtracted rather than the matn re-derived in SQL.
  Future<Hadith?> getDailyHadith(int dayIndex, {int? bookId}) async {
    final pool =
        '''
      FROM hadith
      WHERE sanad_text IS NOT NULL
        AND length(arabic_text) - length(sanad_text) BETWEEN $_dailyMatnMinLength AND $_dailyMatnMaxLength
        ${bookId == null ? '' : 'AND book_id = ?'}
    ''';
    final args = <Object>[?bookId];
    final count =
        Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) $pool', args),
        ) ??
        0;
    if (count == 0) return null;
    final rows = await _db.rawQuery(
      'SELECT * $pool ORDER BY id ASC LIMIT 1 OFFSET ?',
      [...args, dayIndex % count],
    );
    return rows.isEmpty ? null : _hadithFromRow(rows.first);
  }

  /// Shorter than this, a matn is mostly a fragment that only makes sense
  /// beside the narration around it.
  static const int _dailyMatnMinLength = 100;
  static const int _dailyMatnMaxLength = 300;

  /// Every hadith whose row id is in [ids], by id — ids not in the
  /// database are simply absent from the result.
  Future<Map<int, Hadith>> getHadithsByIds(Iterable<int> ids) async {
    final result = <int, Hadith>{};
    for (final chunk in _chunks(ids.toSet().toList())) {
      final rows = await _db.query(
        'hadith',
        where: 'id IN (${List.filled(chunk.length, '?').join(',')})',
        whereArgs: chunk,
      );
      for (final row in rows) {
        final hadith = _hadithFromRow(row);
        result[hadith.id] = hadith;
      }
    }
    return result;
  }

  /// Every hadith whose `hadith_key` is in [keys], by key — keys not in the
  /// database are simply absent from the result. A key saved before the
  /// Books9 rebuild that has since changed shape ("muslim:8a" is now
  /// "muslim:8") resolves through `hadith_key_alias`, still under the key
  /// it was asked for.
  Future<Map<String, Hadith>> getHadithsByKeys(Iterable<String> keys) async {
    final result = <String, Hadith>{};
    for (final chunk in _chunks(keys.toSet().toList())) {
      final rows = await _db.query(
        'hadith',
        where: 'hadith_key IN (${List.filled(chunk.length, '?').join(',')})',
        whereArgs: chunk,
      );
      for (final row in rows) {
        final hadith = _hadithFromRow(row);
        result[hadith.hadithKey!] = hadith;
      }
    }
    final missing = keys.toSet().difference(result.keys.toSet()).toList();
    for (final chunk in _chunks(missing)) {
      final rows = await _db.rawQuery('''
        SELECT h.*, a.old_key FROM hadith_key_alias a
        JOIN hadith h ON h.hadith_key = a.hadith_key
        WHERE a.old_key IN (${List.filled(chunk.length, '?').join(',')})
        ''', chunk);
      for (final row in rows) {
        result[row['old_key']! as String] = _hadithFromRow(row);
      }
    }
    return result;
  }

  /// Which numbering `hadith.id` is in — `hadith_meta.id_epoch`, see
  /// `tool/hadith_keys.py`. Null for a database built before it existed.
  Future<int?> getIdEpoch() async {
    try {
      final rows = await _db.query(
        'hadith_meta',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: ['id_epoch'],
      );
      return rows.isEmpty ? null : int.tryParse(rows.first['value']! as String);
    } on DatabaseException {
      return null;
    }
  }

  /// [hadithId]'s gradings from `hadith_grades`, one per grader — empty
  /// when it has none, or for a database built before that table existed.
  Future<List<HadithGradeRecord>> getGrades(int hadithId) async {
    try {
      final rows = await _db.query(
        'hadith_grades',
        where: 'hadith_id = ?',
        whereArgs: [hadithId],
        orderBy: 'id ASC',
      );
      return [
        for (final row in rows)
          HadithGradeRecord(
            hadithId: row['hadith_id']! as int,
            grader: row['grader'] as String?,
            grade: row['grade']! as String,
            detail: row['detail'] as String?,
            source: row['source']! as String,
          ),
      ];
    } on DatabaseException {
      return const [];
    }
  }

  /// [hadithId]'s narrator chain in chain order, each link with its
  /// narrator's profile where `hadith_narrators` has one — empty when its
  /// text marks no narrator.
  Future<List<HadithChainLink>> getChain(int hadithId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT p.*, p.narrator_id AS p_id, c.position,
             c.narrator_id AS link_id, c.name_as_written
      FROM hadith_chain c
      LEFT JOIN hadith_narrators p ON p.narrator_id = c.narrator_id
      WHERE c.hadith_id = ?
      ORDER BY c.position
      ''',
      [hadithId],
    );
    return [
      for (final row in rows)
        HadithChainLink(
          position: row['position']! as int,
          narratorId: row['link_id']! as int,
          nameAsWritten: row['name_as_written'] as String?,
          nameCanonical: row['full_name'] as String?,
          profile: row['p_id'] == null ? null : _narratorFromRow(row),
        ),
    ];
  }

  /// Narrator [narratorId]'s profile, or null when there is none.
  Future<NarratorProfile?> getNarrator(int narratorId) async {
    final rows = await _db.query(
      'hadith_narrators',
      where: 'narrator_id = ?',
      whereArgs: [narratorId],
    );
    return rows.isEmpty ? null : _narratorFromRow(rows.first);
  }

  /// What the critics said of narrator [narratorId], in the edition's order.
  Future<List<NarratorCriticOpinion>> getCriticOpinions(int narratorId) async {
    final rows = await _db.query(
      'hadith_narrator_opinions',
      where: 'narrator_id = ?',
      whereArgs: [narratorId],
      orderBy: 'position',
    );
    return [
      for (final row in rows)
        NarratorCriticOpinion(
          critic: row['critic'] as String?,
          opinion: row['opinion'] as String?,
        ),
    ];
  }

  /// The hadiths the takhrij links with [hadithId], in reading order, each
  /// with `hadith_related.kind` (1 mutaba'ah, 2 shahid, 0 unclassified).
  Future<List<({Hadith hadith, int kind})>> getRelated(int hadithId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT h.*, r.kind AS related_kind
      FROM hadith_related r
      JOIN hadith h ON h.id = r.related_id
      WHERE r.hadith_id = ?
      ORDER BY h.book_id, h.id
      ''',
      [hadithId],
    );
    return [
      for (final row in rows)
        (hadith: _hadithFromRow(row), kind: row['related_kind']! as int),
    ];
  }

  /// [hadithId]'s `hadith_markup` JSON, or null.
  Future<String?> getMarkup(int hadithId) =>
      _text('SELECT segments FROM hadith_markup WHERE hadith_id = ?', hadithId);

  /// [hadithId]'s شرح, or null.
  Future<String?> getSharh(int hadithId) =>
      _text('SELECT text FROM hadith_sharh WHERE hadith_id = ?', hadithId);

  Future<String?> getGharibMeaning(int id) =>
      _text('SELECT meaning FROM hadith_gharib WHERE id = ?', id);

  Future<String?> getFootnote(int id) =>
      _text('SELECT text FROM hadith_footnotes WHERE id = ?', id);

  Future<String?> _text(String sql, int id) async {
    final rows = await _db.rawQuery(sql, [id]);
    return rows.isEmpty ? null : rows.first.values.first as String?;
  }

  static NarratorProfile _narratorFromRow(Map<String, Object?> row) =>
      NarratorProfile(
        narratorId: (row['p_id'] ?? row['narrator_id'])! as int,
        name: row['name'] as String?,
        nameEn: null,
        lineage: row['full_name'] as String?,
        kunya: row['kunya'] as String?,
        generation: row['tabaka'] as int?,
        deathYear: row['death'] as String?,
        reliabilityLabel: row['verdict'] as String?,
        reliabilityLabelEn: null,
        residence: row['residence'] as String?,
        inBukhari: false,
        inMuslim: false,
        reliabilityTier: row['tier'] as int?,
        nasab: row['nasab'] as String?,
        epithet: row['laqab'] as String?,
        birthYear: row['birth'] as String?,
        deathPlace: row['death_place'] as String?,
        notes: row['notes'] as String?,
      );

  /// SQLite's default bound-parameter limit is 999.
  static Iterable<List<T>> _chunks<T>(List<T> items, [int size = 500]) sync* {
    for (var i = 0; i < items.length; i += size) {
      yield items.sublist(i, i + size > items.length ? items.length : i + size);
    }
  }

  /// Other rows sharing [chapterId] and [hadithNumber], excluding
  /// [excludeId] — sunnah.com's own lettered variants (8a/8b/8c) of one
  /// hadith number. Scoped to the chapter rather than the whole book — see
  /// `HadithRepository.getRelatedNarrations` for why book-wide matching is
  /// unsafe for some collections.
  Future<List<Hadith>> getRelatedNarrations(
    int chapterId,
    int hadithNumber,
    int excludeId,
  ) async {
    final rows = await _db.query(
      'hadith',
      where: 'chapter_id = ? AND hadith_number = ? AND id != ?',
      whereArgs: [chapterId, hadithNumber, excludeId],
      orderBy: 'id ASC',
    );
    return rows.map(_hadithFromRow).toList(growable: false);
  }

  /// Hadiths whose displayed number is [number] — see
  /// `HadithRepository.searchByNumber`.
  Future<List<Hadith>> getByNumber(int number, {int limit = 50}) async {
    // Also an entry's further numbers (`in_book_reference`, "3994" or
    // "953,955" — see `Hadith.inBookReference`): 3994 finds the 3993 the
    // edition joins it into.
    final rows = await _db.query(
      'hadith',
      where:
          'hadith_number = ? OR (in_book_reference IS NOT NULL AND '
          "',' || REPLACE(in_book_reference, ' ', '') || ',' LIKE ?)",
      whereArgs: [number, '%,$number,%'],
      orderBy: 'book_id ASC, id ASC',
      limit: limit,
    );
    return rows.map(_hadithFromRow).toList(growable: false);
  }

  /// Every Baab that has at least one hadith, with its Kitab — for the Baab
  /// search index (see `HadithRepositoryImpl.searchBaabs`), in page order.
  Future<List<HadithBaabMatch>> getBaabMatchesForSearch() async {
    final rows = await _db.rawQuery('''
      SELECT bb.id, bb.chapter_id, bb.baab_number, bb.title_ar, bb.title_en,
             c.book_id, c.chapter_number, c.source_id,
             c.title_ar AS chapter_title_ar, c.title_en AS chapter_title_en
      FROM hadith_baabs bb
      JOIN hadith_chapters c ON c.id = bb.chapter_id
      WHERE EXISTS (SELECT 1 FROM hadith h WHERE h.baab_id = bb.id)
      ORDER BY bb.id
    ''');
    return rows
        .map(
          (row) => HadithBaabMatch(
            baab: _baabFromRow(row),
            chapter: _chapterFromRow({
              'id': row['chapter_id'],
              'book_id': row['book_id'],
              'chapter_number': row['chapter_number'],
              'source_id': row['source_id'],
              'title_ar': row['chapter_title_ar'],
              'title_en': row['chapter_title_en'],
            }),
          ),
        )
        .toList(growable: false);
  }

  /// The first [limit] hadiths, in reading order, whose `hadith_search`
  /// [column] (`text` or `chain`, already normalized as
  /// `ArabicText.normalize` normalizes) contains [needle] — a plain
  /// substring, so a word is found under an attached prefix too.
  Future<List<Hadith>> searchNormalized(
    String needle, {
    required String column,
    required int limit,
  }) async {
    assert(column == 'text' || column == 'chain');
    // The index lives in its own file, so this is two reads: the matching
    // ids from it, then those hadiths from the content database.
    final search = await _search.database();
    final hits = await search.rawQuery(
      'SELECT hadith_id FROM hadith_search '
      'WHERE instr($column, ?) > 0 ORDER BY hadith_id LIMIT ?',
      [needle, limit],
    );
    if (hits.isEmpty) return const [];
    final ids = [for (final r in hits) r['hadith_id']! as int];
    final rows = await _db.rawQuery(
      'SELECT * FROM hadith WHERE id IN (${List.filled(ids.length, '?').join(',')}) '
      'ORDER BY id',
      ids,
    );
    return rows.map(_hadithFromRow).toList(growable: false);
  }

  static HadithBook _bookFromRow(Map<String, Object?> row) => HadithBook(
    id: row['id'] as int,
    slug: row['slug'] as String,
    nameAr: row['name_ar'] as String,
    nameEn: row['name_en'] as String,
    sortOrder: row['sort_order'] as int,
  );

  static HadithChapter _chapterFromRow(Map<String, Object?> row) =>
      HadithChapter(
        id: row['id'] as int,
        bookId: row['book_id'] as int,
        chapterNumber: row['chapter_number'] as int,
        sourceId: row['source_id'] as String?,
        titleAr: row['title_ar'] as String?,
        titleEn: row['title_en'] as String?,
        // Absent from a database built before Kitabs kept their full
        // wording — read as none.
        introAr: row['intro_ar'] as String?,
      );

  static HadithBaab _baabFromRow(Map<String, Object?> row) => HadithBaab(
    id: row['id'] as int,
    chapterId: row['chapter_id'] as int,
    baabNumber: row['baab_number'] as String?,
    titleAr: row['title_ar'] as String?,
    titleEn: row['title_en'] as String?,
    introAr: row['intro_ar'] as String?,
    introEn: row['intro_en'] as String?,
  );

  static Hadith _hadithFromRow(Map<String, Object?> row) => Hadith(
    id: row['id'] as int,
    bookId: row['book_id'] as int,
    chapterId: row['chapter_id'] as int,
    baabId: row['baab_id'] as int?,
    hadithNumber: row['hadith_number'] as int?,
    reference: row['reference'] as String,
    inBookReference: row['in_book_reference'] as String?,
    narrator: row['narrator'] as String?,
    arabicText: row['arabic_text'] as String,
    translationText: row['translation_text'] as String?,
    grade: row['grade'] as String?,
    sanadText: row['sanad_text'] as String?,
    note: row['note'] as String?,
    hadithKey: row['hadith_key'] as String?,
    volumePage: row['volume_page'] as String?,
    hadithType: row['hadith_type'] as String?,
  );
}
