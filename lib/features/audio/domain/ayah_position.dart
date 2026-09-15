import 'package:flutter/foundation.dart';

/// One playback position: a Surah and the ayah within it.
@immutable
class AyahPosition {
  final int surah;
  final int ayah;

  const AyahPosition(this.surah, this.ayah);

  @override
  bool operator ==(Object other) =>
      other is AyahPosition && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);

  @override
  String toString() => 'AyahPosition($surah:$ayah)';
}
