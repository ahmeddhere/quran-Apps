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

  const AudioDownloadProgress({
    required this.reciterId,
    required this.completed,
    required this.total,
  });

  /// 0..1, or 1 if [total] is somehow zero — nothing left to show a bar for.
  double get fraction => total == 0 ? 1 : completed / total;

  @override
  bool operator ==(Object other) =>
      other is AudioDownloadProgress &&
      other.reciterId == reciterId &&
      other.completed == completed &&
      other.total == total;

  @override
  int get hashCode => Object.hash(reciterId, completed, total);

  @override
  String toString() =>
      'AudioDownloadProgress(reciter: $reciterId, $completed/$total)';
}
