import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../audio/data/timing_files.dart';
import '../domain/hadith.dart';
import '../domain/hadith_book.dart';

/// A stretch of one recorded lesson in which a hadith is explained.
@immutable
class HadithTafsirClip {
  /// The lesson's name on the server, without its extension (`501-502`).
  final String lesson;
  final Duration start;
  final Duration end;

  const HadithTafsirClip(this.lesson, this.start, this.end);

  @override
  bool operator ==(Object other) =>
      other is HadithTafsirClip &&
      other.lesson == lesson &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(lesson, start, end);
}

/// Where each hadith of Sahih al-Bukhari is explained in the recorded
/// lessons.
///
/// Published with `tool/publish_hadith_tafsir_timings.py` as
/// `hadith_tafsir/<setId>` of the timing files (see [TimingFiles]): one file
/// with every lesson, about 70 KB. [sync] keeps a copy on the phone, so only a
/// changed set is downloaded again and the timings are there offline.
class HadithTafsirTimings extends ChangeNotifier {
  HadithTafsirTimings({required File file, TimingFiles? server})
    : _file = file,
      _server = server;

  /// Bukhari's catalog id, of [TimingKind.hadithTafsir].
  static const int setId = 1;
  static const String fileName = 'hadith_timings';

  /// Numbers the lessons split in two ("3417-1", "3417-2") that the app has
  /// as a single hadith.
  static const Set<int> _splitOnlyInLessons = {3417};

  final File _file;
  final TimingFiles? _server;

  String? _version;
  String? _bookSlug;
  Map<int, List<_Entry>> _byNumber = const {};

  bool get isEmpty => _byNumber.isEmpty;

  /// Reads the copy kept on the phone, if there is one.
  Future<void> load() async {
    try {
      if (!await _file.exists()) return;
      _apply(jsonDecode(await _file.readAsString()) as Map<String, Object?>);
      notifyListeners();
    } on Object catch (error) {
      // A damaged copy: [sync] fetches a new one.
      debugPrint('HadithTafsirTimings: saved copy not read ($error)');
    }
  }

  /// Fetches the published timings when they differ from the copy held.
  /// Returns whether they did; throws on any failure, keeping that copy.
  Future<bool> sync() async {
    final server = _server;
    if (server == null) return false;
    final set = await server.set(TimingKind.hadithTafsir, setId);
    // Not listed: more likely a bad publish than lessons taken back.
    if (set == null) return false;
    final version = set.version;
    if (version == _version) return false;

    final payload = await server.file(set);
    if (versionOf(payload['timings']! as List) != version) {
      throw FormatException('hadith tafsir timings are not $version');
    }
    _apply(payload);
    notifyListeners();
    // Renamed into place, so a write cut short never replaces a good copy.
    final part = File('${_file.path}.part');
    await part.writeAsString(jsonEncode(payload), flush: true);
    await part.rename(_file.path);
    return true;
  }

  /// The version of a set of `[lesson, hadith, start, end]` rows, as the
  /// publisher computes it.
  static String versionOf(List<Object?> rows) {
    final text = StringBuffer('$fileName\n');
    for (final row in rows) {
      text.writeln((row! as List).join(','));
    }
    return sha256.convert(utf8.encode(text.toString())).toString();
  }

  void _apply(Map<String, Object?> payload) {
    final rows = payload['timings']! as List;
    final byNumber = <int, List<_Entry>>{};
    for (final (order, row as List) in rows.indexed) {
      // "7", "3/4" (explained together) or "99-1" (the first numbered 99).
      final parts = (row[1] as String).split('-');
      final entry = _Entry(
        order,
        parts.length > 1 ? int.parse(parts[1]) : null,
        HadithTafsirClip(
          row[0] as String,
          Duration(milliseconds: row[2] as int),
          Duration(milliseconds: row[3] as int),
        ),
      );
      for (final number in parts.first.split('/')) {
        (byNumber[int.parse(number)] ??= []).add(entry);
      }
    }
    _bookSlug = payload['book'] as String?;
    _byNumber = byNumber;
    _version = versionOf(rows);
  }

  /// Where [hadith] of [book] is explained, in listening order; empty when it
  /// is not. More than one clip when an explanation runs on into the next
  /// lesson.
  List<HadithTafsirClip> clipsFor(HadithBook book, Hadith hadith) {
    if (_byNumber.isEmpty || book.slug != _bookSlug) return const [];
    // "bukhari:99#2" is the second hadith numbered 99.
    final key = hadith.hadithKey?.split('#');
    final copy = key != null && key.length > 1 ? int.parse(key[1]) : 1;

    final found = <int, HadithTafsirClip>{};
    for (final number in hadith.hadithNumbers) {
      final entries = _byNumber[number] ?? const <_Entry>[];
      final ownOnly = copy > 1 && entries.any((e) => e.copy == copy);
      for (final entry in entries) {
        final matches =
            entry.copy == copy ||
            (entry.copy == null && !ownOnly) ||
            _splitOnlyInLessons.contains(number);
        if (matches) found[entry.order] = entry.clip;
      }
    }

    final clips = <HadithTafsirClip>[];
    for (final order in found.keys.toList()..sort()) {
      final clip = found[order]!;
      final last = clips.lastOrNull;
      // Joined hadiths explained one straight after the other play as one.
      if (last != null &&
          last.lesson == clip.lesson &&
          last.end == clip.start) {
        clips.last = HadithTafsirClip(clip.lesson, last.start, clip.end);
      } else {
        clips.add(clip);
      }
    }
    return clips;
  }
}

class _Entry {
  /// Its place in the published list, which is in listening order.
  final int order;

  /// Which of several hadiths sharing a number it explains; null for all.
  final int? copy;
  final HadithTafsirClip clip;

  const _Entry(this.order, this.copy, this.clip);
}
