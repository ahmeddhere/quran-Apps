import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../hadith_reader_colors.dart';
import '../isnad_parser.dart';

/// A hadith's full Arabic text — isnad then matn — as one selectable,
/// colour-coded [Text.rich]: blue for each narrator in the chain, red for
/// the Companion it ends at, and the reader's ink for everything else (the
/// connector words holding the chain together, and the matn itself).
///
/// Narrator and Companion names are tappable — see [onNarratorTap] — the
/// matn and connector text is not.
class NarratorSpan extends StatelessWidget {
  final List<IsnadSegment> segments;
  final ValueChanged<String> onNarratorTap;
  final TextStyle? style;

  const NarratorSpan({
    super.key,
    required this.segments,
    required this.onNarratorTap,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);
    final baseStyle = (style ?? const TextStyle()).copyWith(
      color: style?.color ?? colors.onSurface,
    );

    return Text.rich(
      TextSpan(
        children: [
          for (final segment in segments) _spanFor(segment, colors, baseStyle),
        ],
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      selectionColor: colors.accent.withValues(alpha: 0.3),
    );
  }

  InlineSpan _spanFor(
    IsnadSegment segment,
    HadithReaderColors colors,
    TextStyle baseStyle,
  ) {
    switch (segment.type) {
      case IsnadSegmentType.matn:
        return TextSpan(text: segment.text, style: baseStyle);
      case IsnadSegmentType.narrator:
        return TextSpan(
          text: segment.text,
          style: baseStyle.copyWith(
            color: colors.narrator,
            fontWeight: FontWeight.w700,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () => onNarratorTap(segment.text),
        );
      case IsnadSegmentType.companion:
        return TextSpan(
          text: segment.text,
          style: baseStyle.copyWith(
            color: colors.companion,
            fontWeight: FontWeight.w700,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () => onNarratorTap(segment.text),
        );
    }
  }
}
