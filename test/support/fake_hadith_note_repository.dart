import 'package:quran_app/features/hadith/domain/hadith_note.dart';
import 'package:quran_app/features/hadith/domain/hadith_note_repository.dart';

/// In-memory [HadithNoteRepository] for widget tests — the same reason
/// [FakeHadithRepository] stands in for the sqflite-backed one.
class FakeHadithNoteRepository implements HadithNoteRepository {
  final List<HadithNote> notes = [];
  int _nextId = 1;

  @override
  Future<List<HadithNote>> getNotesForHadith(int hadithId) async =>
      notes.where((n) => n.hadithId == hadithId).toList();

  @override
  Future<HadithNote> addNote({
    required int hadithId,
    required String text,
    String? hadithKey,
  }) async {
    final now = DateTime.now();
    final note = HadithNote(
      id: _nextId++,
      hadithId: hadithId,
      text: text,
      createdAt: now,
      updatedAt: now,
    );
    notes.add(note);
    return note;
  }

  @override
  Future<HadithNote> updateNote({required int id, required String text}) async {
    final index = notes.indexWhere((n) => n.id == id);
    final updated = notes[index].copyWith(
      text: text,
      updatedAt: DateTime.now(),
    );
    notes[index] = updated;
    return updated;
  }

  @override
  Future<bool> deleteNote(int id) async {
    final removed = notes.length;
    notes.removeWhere((n) => n.id == id);
    return notes.length < removed;
  }
}
