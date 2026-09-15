import 'package:quran_app/features/notes/domain/word_note.dart';
import 'package:quran_app/features/notes/domain/word_note_repository.dart';

/// In-memory [WordNoteRepository] for widget tests — see [FakeTagRepository]
/// for why: sqflite's I/O never completes inside a widget test's FakeAsync
/// zone. The storage layer itself is covered against a real database in
/// `word_note_repository_test.dart`.
class FakeWordNoteRepository implements WordNoteRepository {
  final List<WordNote> rows = [];
  int _nextId = 1;

  bool sameWord(WordNote n, int surah, int ayah, int word) =>
      n.surahNumber == surah && n.ayahNumber == ayah && n.wordIndex == word;

  @override
  Future<List<WordNote>> getNotesForPage(int pageNumber) async => [
    ...rows.where((n) => n.pageNumber == pageNumber),
  ];

  @override
  Future<List<WordNote>> getAllNotes() async =>
      [...rows]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  @override
  Future<WordNote?> getNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
  }) async {
    for (final n in rows) {
      if (sameWord(n, surahNumber, ayahNumber, wordIndex)) return n;
    }
    return null;
  }

  @override
  Future<WordNote> saveNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
    required int pageNumber,
    required String text,
  }) async {
    final trimmed = text.trim();
    final now = DateTime.now();
    final index = rows.indexWhere(
      (n) => sameWord(n, surahNumber, ayahNumber, wordIndex),
    );
    if (index >= 0) {
      final updated = rows[index].copyWith(
        text: trimmed,
        pageNumber: pageNumber,
        updatedAt: now,
      );
      rows[index] = updated;
      return updated;
    }
    final stored = WordNote(
      id: _nextId++,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      wordIndex: wordIndex,
      pageNumber: pageNumber,
      text: trimmed,
      createdAt: now,
      updatedAt: now,
    );
    rows.add(stored);
    return stored;
  }

  @override
  Future<bool> deleteNote({
    required int surahNumber,
    required int ayahNumber,
    required int wordIndex,
  }) async {
    final before = rows.length;
    rows.removeWhere((n) => sameWord(n, surahNumber, ayahNumber, wordIndex));
    return rows.length != before;
  }
}
