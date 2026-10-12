import 'package:flutter/foundation.dart';

/// One scholar's grading of one hadith, as `assets/hadith.db`'s
/// `hadith_grades` stores it — see `tool/hadith_keys.py`. A hadith can carry
/// several (one per grader); the data never holds an inferred one.
@immutable
class HadithGradeRecord {
  final int hadithId;

  /// Who graded it ("Al-Albani", "Darussalam"), or null where the stored
  /// grade names nobody.
  final String? grader;

  /// The verdict as the grader wrote it ("Hasan Sahih").
  final String grade;

  /// Anything the grader added after the verdict, verbatim — Darussalam's
  /// remarks on Musnad Ahmad, e.g. "[Bukhari 3615 and Muslim 2009]".
  final String? detail;

  /// Where the grading was taken from ("sunnah.com").
  final String source;

  const HadithGradeRecord({
    required this.hadithId,
    required this.grader,
    required this.grade,
    required this.detail,
    required this.source,
  });
}
