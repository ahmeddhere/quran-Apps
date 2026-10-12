/// How a block of a book's text is set on the page.
enum FiqhBlockKind {
  /// The hadith or verse a book opens under — set apart, centred.
  quote,

  /// The basmala — centred and quieter than the text it introduces.
  basmala,

  /// Running text: a ruling, a list of conditions, a definition.
  paragraph,

  /// The editor's note at a section's foot, in small type.
  footnote,
}

/// A stretch of one block's text, bold or not. The books set the head of a
/// ruling ("أَرْكَانُ الْإِسْلَامِ خَمْسَةٌ :") in bold.
class FiqhTextRun {
  final String text;
  final bool bold;

  const FiqhTextRun(this.text, {this.bold = false});
}

class FiqhBlock {
  final FiqhBlockKind kind;
  final List<FiqhTextRun> runs;

  const FiqhBlock(this.kind, this.runs);

  /// The block's text with the bold markers gone.
  String get plainText => runs.map((run) => run.text).join();
}

/// One headed part of a book — a *faṣl*, or a sub-heading under one.
class FiqhSection {
  /// The heading without its brackets, e.g. "في أركان الإسلام".
  final String title;

  /// True for a heading the book sets without the "فصل" label —
  /// "الأحداث", "العورات", "خاتمة …" — and the contents lists indented.
  final bool isSubheading;

  final List<FiqhBlock> blocks;

  const FiqhSection({
    required this.title,
    required this.isSubheading,
    required this.blocks,
  });
}

/// A book's whole text: what comes before its first heading, then its
/// sections in reading order.
///
/// Parsed from the book's bundled text file, one line per block:
///
/// * `## title` starts a *faṣl*; `### title` starts a sub-heading,
/// * `> text` is the opening [FiqhBlockKind.quote],
/// * `~ text` is the [FiqhBlockKind.basmala],
/// * `^ text` is a [FiqhBlockKind.footnote],
/// * any other non-empty line is a [FiqhBlockKind.paragraph],
/// * `**…**` inside a line is bold.
class FiqhText {
  final List<FiqhBlock> intro;
  final List<FiqhSection> sections;

  const FiqhText({required this.intro, required this.sections});

  factory FiqhText.parse(String source) {
    final intro = <FiqhBlock>[];
    final sections = <FiqhSection>[];

    var title = '';
    var isSubheading = false;
    var blocks = intro;

    void closeSection() {
      if (identical(blocks, intro)) return;
      sections.add(
        FiqhSection(
          title: title,
          isSubheading: isSubheading,
          blocks: List.unmodifiable(blocks),
        ),
      );
    }

    for (final raw in source.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('### ') || line.startsWith('## ')) {
        closeSection();
        isSubheading = line.startsWith('### ');
        title = line.substring(isSubheading ? 4 : 3).trim();
        blocks = <FiqhBlock>[];
      } else if (line.startsWith('> ')) {
        blocks.add(_block(FiqhBlockKind.quote, line.substring(2)));
      } else if (line.startsWith('~ ')) {
        blocks.add(_block(FiqhBlockKind.basmala, line.substring(2)));
      } else if (line.startsWith('^ ')) {
        blocks.add(_block(FiqhBlockKind.footnote, line.substring(2)));
      } else {
        blocks.add(_block(FiqhBlockKind.paragraph, line));
      }
    }
    closeSection();

    return FiqhText(
      intro: List.unmodifiable(intro),
      sections: List.unmodifiable(sections),
    );
  }

  static FiqhBlock _block(FiqhBlockKind kind, String line) {
    final runs = <FiqhTextRun>[];
    // Even-numbered pieces between `**` markers are plain, odd are bold.
    final pieces = line.split('**');
    for (var i = 0; i < pieces.length; i++) {
      if (pieces[i].isEmpty) continue;
      runs.add(FiqhTextRun(pieces[i], bold: i.isOdd));
    }
    return FiqhBlock(kind, List.unmodifiable(runs));
  }
}
