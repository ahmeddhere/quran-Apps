import 'package:flutter/foundation.dart';

/// How far an [AudioDownloadController] run for one reciter has gotten —
/// what the reader bar shows beside that reciter's name while it runs.
@immutable
class AudioDownloadProgress {
  /// Which reciter this run is fetching audio for — a download in flight
  /// for a reciter the reader has since switched away from should not be
  /// mistaken for progress on the one now showing.
  final int reciterId;

  final int completed;
  final int total;

  /// The run's progress counting the file in flight too, 0..1 — null when
  /// only whole files are known. A gapless reciter's surah is one file, so
  /// without it [fraction] would read 0 until the whole download is in.
  final double? exactFraction;

  const AudioDownloadProgress({
    required this.reciterId,
    required this.completed,
    required this.total,
    this.exactFraction,
  });

  /// 0..1, or 1 if [total] is somehow zero — nothing left to show a bar for.
  double get fraction =>
      exactFraction ?? (total == 0 ? 1 : completed / total);

  @override
  bool operator ==(Object other) =>
      other is AudioDownloadProgress &&
      other.reciterId == reciterId &&
      other.completed == completed &&
      other.total == total &&
      other.exactFraction == exactFraction;

  @override
  int get hashCode => Object.hash(reciterId, completed, total, exactFraction);

  @override
  String toString() =>
      'AudioDownloadProgress(reciter: $reciterId, $completed/$total'
      '${exactFraction == null ? '' : ', $exactFraction'})';
}
