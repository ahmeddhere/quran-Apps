import 'dart:convert';

import 'package:flutter/foundation.dart';

/// What one marked run of [HadithMarkup] is — the source edition's own
/// markup, carried over by `tool/build_hadith_db_books9.py`.
enum HadithSpanKind {
  /// A narrator of the isnad; [HadithSpan.refId] is their
  /// `hadith_narrators.narrator_id`.
  narrator,

  /// The Companion the chain ends at; [HadithSpan.refId] as [narrator].
  companion,

  /// A Quran quotation, printed inside ﴿ ﴾.
  quran,

  /// A rare word; [HadithSpan.refId] is its `hadith_gharib.id`.
  gharib,

  /// A footnote of the edition, zero-width; [HadithSpan.refId] is its
  /// `hadith_footnotes.id`.
  footnote,
}

/// One marked run of a hadith's text, `[start, end)` in UTF-16 units.
@immutable
class HadithSpan {
  final HadithSpanKind kind;
  final int start;
  final int end;
  final int? refId;

  const HadithSpan({
    required this.kind,
    required this.start,
    required this.end,
    this.refId,
  });
}

/// A `[start, end)` range of [HadithMarkup.text].
typedef HadithTextRange = ({int start, int end});

/// The structure of one hadith's `arabic_text`, from `hadith_markup`: where
/// its isnad ends and its matn starts and ends — anything after the matn is
/// the tail (the compiler's remark, another chain) — and the narrators,
/// Quran quotations, rare words and footnotes inside it.
@immutable
class HadithMarkup {
  final String text;
  final int isnadEnd;
  final int matnStart;
  final int matnEnd;

  /// In text order.
  final List<HadithSpan> spans;

  const HadithMarkup({
    required this.text,
    required this.isnadEnd,
    required this.matnStart,
    required this.matnEnd,
    required this.spans,
  });

  /// [text]'s markup from its stored JSON — see
  /// `tool/build_hadith_db_books9.py`'s `flatten`. Null when [json] is
  /// missing or doesn't fit [text], so a reader falls back to plain text
  /// rather than slicing out of range.
  static HadithMarkup? parse(String text, String? json) {
    if (json == null) return null;
    try {
      final data = jsonDecode(json) as Map<String, dynamic>;
      final regions = (data['r'] as List).cast<int>();
      final spans = <HadithSpan>[
        for (final raw in data['s'] as List) ?_spanFrom(raw as List),
      ];
      final markup = HadithMarkup(
        text: text,
        isnadEnd: regions[0],
        matnStart: regions[1],
        matnEnd: regions[2],
        spans: spans,
      );
      final fits =
          markup.isnadEnd <= markup.matnStart &&
          markup.matnStart <= markup.matnEnd &&
          markup.matnEnd <= text.length &&
          spans.every((s) => s.start <= s.end && s.end <= text.length);
      return fits ? markup : null;
    } on Object {
      return null;
    }
  }

  static HadithSpan? _spanFrom(List raw) {
    final kind = switch (raw[0]) {
      'n' => HadithSpanKind.narrator,
      'c' => HadithSpanKind.companion,
      'q' => HadithSpanKind.quran,
      'g' => HadithSpanKind.gharib,
      'f' => HadithSpanKind.footnote,
      _ => null,
    };
    if (kind == null) return null;
    return HadithSpan(
      kind: kind,
      start: raw[1] as int,
      end: raw[2] as int,
      refId: raw.length > 3 ? raw[3] as int : null,
    );
  }

  /// The chain of transmission, up to where the matn opens.
  HadithTextRange get isnad => (start: 0, end: isnadEnd);

  /// The saying itself.
  HadithTextRange get matn => (start: matnStart, end: matnEnd);

  /// What follows the matn — empty when nothing does.
  HadithTextRange get tail => (start: matnEnd, end: text.length);

  String slice(HadithTextRange range) =>
      text.substring(range.start, range.end).trim();

  bool hasText(HadithTextRange range) => slice(range).isNotEmpty;

  /// The spans inside [range], in order. A footnote sitting exactly on a
  /// boundary belongs to the region before it.
  Iterable<HadithSpan> spansIn(HadithTextRange range) => spans.where(
    (s) =>
        s.start >= range.start &&
        s.end <= range.end &&
        !(s.start == s.end && s.start == range.start && range.start > 0),
  );
}
