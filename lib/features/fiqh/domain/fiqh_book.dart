import 'fiqh_text.dart';

/// One line of a book's contents.
class FiqhEntry {
  final String title;

  /// True when the contents list and the page set the title under a "فصل"
  /// label, as Safinat al-Najaa's own headings are. The other books' titles
  /// already say what they are ("كتاب الطهارة", "باب الوضوء").
  final bool labelled;

  /// True for a book-level heading — a "كتاب", or a chapter a book sets at
  /// that level under another name — which the contents list shows as a row
  /// of its own, with the entries after it grouped under it (see
  /// [FiqhGroup]).
  final bool isHead;

  const FiqhEntry(this.title, {required this.labelled, this.isHead = false});
}

/// A Fiqh book as the reader sees it: a contents list, and each entry's text
/// fetched when its page is opened — so a book of tens of megabytes is never
/// held in memory whole.
abstract class FiqhBook {
  List<FiqhEntry> get entries;

  /// The paragraphs under [entries]`[index]`.
  Future<List<FiqhBlock>> blocks(int index);
}

/// A run of [FiqhBook.entries] the contents list shows as one row: a
/// book-level heading ([FiqhEntry.isHead], a "كتاب") and everything under it
/// up to the next one. An entry before the first heading, or in a book with
/// none (Safinat), is a group of its own.
class FiqhGroup {
  /// Index of the group's first entry (its "كتاب") and one past its last.
  final int start;
  final int end;

  const FiqhGroup(this.start, this.end);

  int get length => end - start;

  /// Index of the first entry under the "كتاب" — past the "كتاب" itself and
  /// any repeat of it right after (some books list the same "كتاب" twice).
  /// Equal to [end] when nothing else is under it.
  int partsStart(List<FiqhEntry> entries) {
    final head = entries[start];
    var i = start + 1;
    while (i < end && !entries[i].labelled && entries[i].title == head.title) {
      i++;
    }
    return i;
  }

  static List<FiqhGroup> of(List<FiqhEntry> entries) {
    final starts = <int>[];
    String? bookTitle; // the "كتاب" the current group opened with
    var previousWasHead = false;
    for (var i = 0; i < entries.length; i++) {
      final title = entries[i].title;
      if (entries[i].isHead) {
        // The same "كتاب" listed twice in a row stays one group.
        if (!(previousWasHead && title == bookTitle)) starts.add(i);
        bookTitle = title;
        previousWasHead = true;
      } else {
        if (bookTitle == null) starts.add(i);
        previousWasHead = false;
      }
    }
    return [
      for (var i = 0; i < starts.length; i++)
        FiqhGroup(
          starts[i],
          i + 1 < starts.length ? starts[i + 1] : entries.length,
        ),
    ];
  }
}

/// A book small enough to be parsed whole — Safinat al-Najaa, bundled as a
/// hand-set text file (see [FiqhText]).
class FiqhTextBook implements FiqhBook {
  final FiqhText text;

  FiqhTextBook(this.text)
    : entries = List.unmodifiable([
        for (final section in text.sections)
          FiqhEntry(section.title, labelled: !section.isSubheading),
      ]);

  @override
  final List<FiqhEntry> entries;

  @override
  Future<List<FiqhBlock>> blocks(int index) async =>
      text.sections[index].blocks;
}
