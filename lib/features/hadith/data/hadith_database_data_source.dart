import 'package:sqflite/sqflite.dart';

import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import '../domain/hadith_grade_record.dart';
import '../domain/hadith_scholarly.dart';

/// Reads the Nine Books from the bundled `assets/hadith.db` — see
/// `HadithDatabase` and `tool/build_hadith_db.py`.
class HadithDatabaseDataSource {
  final Database _db;

  const HadithDatabaseDataSource(this._db);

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
  Future<Hadith?> getDailyHadith(int dayIndex) async {
    const pool =
        '''
      FROM hadith
      WHERE sanad_text IS NOT NULL
        AND length(arabic_text) - length(sanad_text) BETWEEN $_dailyMatnMinLength AND $_dailyMatnMaxLength
        AND book_id IN (
          SELECT id FROM hadith_books WHERE slug IN ('bukhari', 'muslim')
        )
    ''';
    final count =
        Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) $pool')) ?? 0;
    if (count == 0) return null;
    final rows = await _db.rawQuery(
      'SELECT * $pool ORDER BY id ASC LIMIT 1 OFFSET ?',
      [dayIndex % count],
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
  /// database are simply absent from the result.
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

  /// [hadithKey]'s narrator chain in chain order, each link with its
  /// narrator's profile where `sunnah_narrators` has one — empty when the
  /// data has no chain for it, or in a database predating these tables.
  Future<List<HadithChainLink>> getChain(String hadithKey) async {
    try {
      final rows = await _db.rawQuery(
        '''
        SELECT n.position, n.narrator_id, n.name_as_written, n.name_canonical,
               p.narrator_id AS p_id, p.name, p.name_en, p.lineage, p.kunya,
               p.generation, p.death_year, p.reliability_label,
               p.reliability_label_en, p.residence, p.in_bukhari, p.in_muslim,
               p.reliability_tier, p.nasab, p.epithet, p.alt_name
        FROM sunnah_narrator_ahadith n
        LEFT JOIN sunnah_narrators p ON p.narrator_id = n.narrator_id
        WHERE n.hadith_key = ?
        ORDER BY n.position
        ''',
        [hadithKey],
      );
      return [
        for (final row in rows)
          HadithChainLink(
            position: row['position']! as int,
            narratorId: row['narrator_id']! as int,
            nameAsWritten: row['name_as_written'] as String?,
            nameCanonical: row['name_canonical'] as String?,
            profile: row['p_id'] == null ? null : _narratorFromRow(row),
          ),
      ];
    } on DatabaseException {
      return const [];
    }
  }

  /// Narrator [narratorId]'s profile, or null when there is none.
  Future<NarratorProfile?> getNarrator(int narratorId) async {
    try {
      final rows = await _db.query(
        'sunnah_narrators',
        where: 'narrator_id = ?',
        whereArgs: [narratorId],
      );
      return rows.isEmpty ? null : _narratorFromRow(rows.first);
    } on DatabaseException {
      return null;
    }
  }

  /// What the critics said of narrator [narratorId], in sunnah.com's order.
  Future<List<NarratorCriticOpinion>> getCriticOpinions(int narratorId) async {
    try {
      final rows = await _db.query(
        'sunnah_narrator_critic_opinions',
        where: 'narrator_id = ?',
        whereArgs: [narratorId],
        orderBy: 'position',
      );
      return [
        for (final row in rows)
          NarratorCriticOpinion(
            critic: row['critic_name'] as String?,
            opinion: row['opinion'] as String?,
          ),
      ];
    } on DatabaseException {
      return const [];
    }
  }

  /// [hadithKey]'s gradings as sunnah.com prints them, in page order.
  Future<List<SunnahGrade>> getSunnahGrades(String hadithKey) async {
    try {
      final rows = await _db.query(
        'sunnah_hadith_grades',
        where: 'hadith_key = ?',
        whereArgs: [hadithKey],
        orderBy: 'arabicURN, position',
      );
      return [
        for (final row in rows)
          SunnahGrade(
            gradeEn: row['grade_en'] as String?,
            gradedByEn: row['graded_by_en'] as String?,
            gradeAr: row['grade_ar'] as String?,
            gradedByAr: row['graded_by_ar'] as String?,
          ),
      ];
    } on DatabaseException {
      return const [];
    }
  }

  /// What sunnah.com prints after [hadithKey]'s stored text, and its
  /// English where the stored row has none — see [HadithFullText].
  Future<HadithFullText> getHadithText(String hadithKey) async {
    try {
      final rows = await _db.query(
        'sunnah_hadith_text',
        columns: ['arabic_after', 'english_full'],
        where: 'hadith_key = ?',
        whereArgs: [hadithKey],
        limit: 1,
      );
      if (rows.isEmpty) return HadithFullText.none;
      return HadithFullText(
        arabicAfter: rows.first['arabic_after'] as String?,
        englishFull: rows.first['english_full'] as String?,
      );
    } on DatabaseException {
      return HadithFullText.none;
    }
  }

  /// Every narration sunnah.com groups with [hadithKey] — the members of
  /// its clusters, itself excluded, each link once, in cluster order — as
  /// (reference, hadith_key or null for a collection this app lacks).
  Future<List<({String reference, String? hadithKey})>> getClusterMembers(
    String hadithKey,
  ) async {
    try {
      final rows = await _db.rawQuery(
        '''
        SELECT m.href, MIN(m.reference) AS reference, MIN(m.hadith_key) AS hadith_key,
               MIN(m.rowid) AS first_row
        FROM sunnah_cluster_hadith m
        WHERE m.cluster_id IN (
          SELECT cluster_id FROM sunnah_cluster_hadith WHERE hadith_key = ?
        ) AND (m.hadith_key IS NULL OR m.hadith_key != ?)
        GROUP BY m.href
        ORDER BY first_row
        ''',
        [hadithKey, hadithKey],
      );
      return [
        for (final row in rows)
          (
            reference:
                (row['reference'] as String?) ?? (row['href']! as String),
            hadithKey: row['hadith_key'] as String?,
          ),
      ];
    } on DatabaseException {
      return const [];
    }
  }

  /// For each of [hadithKeys], the Companions its chain names — narrators
  /// of generation 1 carrying a [companionLabels] label. Keys with no
  /// chain are absent.
  Future<Map<String, Set<int>>> getCompanions(
    Iterable<String> hadithKeys,
  ) async {
    final result = <String, Set<int>>{};
    final labels = companionLabels.toList();
    try {
      for (final chunk in _chunks(hadithKeys.toSet().toList(), 400)) {
        final rows = await _db.rawQuery(
          '''
          SELECT n.hadith_key,
                 CASE WHEN p.generation = 1
                       AND p.reliability_label IN (${List.filled(labels.length, '?').join(',')})
                      THEN n.narrator_id END AS companion
          FROM sunnah_narrator_ahadith n
          LEFT JOIN sunnah_narrators p ON p.narrator_id = n.narrator_id
          WHERE n.hadith_key IN (${List.filled(chunk.length, '?').join(',')})
          ''',
          [...labels, ...chunk],
        );
        for (final row in rows) {
          final set = result.putIfAbsent(
            row['hadith_key']! as String,
            () => {},
          );
          if (row['companion'] case final int id) set.add(id);
        }
      }
    } on DatabaseException {
      return const {};
    }
    return result;
  }

  static NarratorProfile _narratorFromRow(Map<String, Object?> row) =>
      NarratorProfile(
        narratorId: (row['p_id'] ?? row['narrator_id'])! as int,
        name: row['name'] as String?,
        nameEn: row['name_en'] as String?,
        lineage: row['lineage'] as String?,
        kunya: row['kunya'] as String?,
        generation: row['generation'] as int?,
        deathYear: row['death_year'] as String?,
        reliabilityLabel: row['reliability_label'] as String?,
        reliabilityLabelEn: row['reliability_label_en'] as String?,
        residence: row['residence'] as String?,
        inBukhari: row['in_bukhari'] == 1,
        inMuslim: row['in_muslim'] == 1,
        reliabilityTier: int.tryParse(
          ((row['reliability_tier'] as String?) ?? '').replaceFirst(
            'grade-',
            '',
          ),
        ),
        nasab: row['nasab'] as String?,
        epithet: row['epithet'] as String?,
        altName: row['alt_name'] as String?,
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
    final rows = await _db.query(
      'hadith',
      where: 'hadith_number = ?',
      whereArgs: [number],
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

  /// Every hadith, for the search index — see `HadithRepositoryImpl.search`.
  /// A lean column set rather than `SELECT *`: search only ever needs the
  /// text to match against and enough of the row to build a [Hadith] once a
  /// result is actually opened.
  Future<List<Hadith>> getAllForSearch() async {
    final rows = await _db.query('hadith', orderBy: 'id ASC');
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
  );
}
