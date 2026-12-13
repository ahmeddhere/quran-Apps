import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/audio_downloader.dart';
import '../domain/reciter.dart';
import 'reciter_audio_directory.dart';

/// One row of a quran.app timing database's `timings(sura, ayah, time)`
/// table: [timeMs] is where the ayah starts in its surah file. Ayah 999 is
/// the database's own marker for where the surah's recitation ends.
typedef AyahStartTime = ({int surah, int ayah, int timeMs});

/// A gapless reciter's ayah timings as Quran for Android gets them: one
/// SQLite database per reciter, `<db>.zip` from quran.app, unzipped to
/// `<db>.db` in the reciter's audio folder and downloaded only once.
class QuranAppTimingDatabase {
  const QuranAppTimingDatabase._();

  static const String baseUrl = 'https://files.quran.app/hafs/databases/audio/';

  /// The ayah number a database uses to mark the end of a surah.
  static const int endMarkerAyah = 999;

  static Uri urlFor(String databaseName) =>
      Uri.parse('$baseUrl$databaseName.zip');

  /// Where [reciter]'s database lives, or null when it has none.
  static File? fileFor(Directory audioRoot, Reciter reciter) {
    final name = reciter.databaseName;
    if (name == null) return null;
    return File(
      p.join(reciterAudioDirectory(audioRoot, reciter).path, '$name.db'),
    );
  }

  static bool isDownloaded(Directory audioRoot, Reciter reciter) =>
      fileFor(audioRoot, reciter)?.existsSync() ?? false;

  /// Fetches and unzips [reciter]'s database, unless it is already there.
  /// [onBytes] reports the zip's bytes as they arrive when [downloader] can.
  static Future<void> download(
    Directory audioRoot,
    Reciter reciter,
    AudioDownloader downloader, {
    void Function(int received, int? total)? onBytes,
  }) async {
    final target = fileFor(audioRoot, reciter);
    if (target == null || target.existsSync()) return;
    final url = urlFor(reciter.databaseName!);
    final Uint8List zip =
        onBytes != null && downloader is ProgressAudioDownloader
        ? await downloader.downloadWithProgress(url, onBytes)
        : await downloader.download(url);
    final entry = ZipDecoder()
        .decodeBytes(zip)
        .files
        .where((f) => f.isFile && f.name.endsWith('.db'))
        .firstOrNull;
    if (entry == null) {
      throw FormatException('$url holds no .db file');
    }
    await target.parent.create(recursive: true);
    // Beside the real name, then renamed: a killed run never leaves a
    // truncated database that [isDownloaded] would take as whole.
    final partial = File('${target.path}.part');
    await partial.writeAsBytes(entry.content as List<int>);
    await partial.rename(target.path);
  }

  /// Every row of the database at [file], or null when it cannot be read.
  static Future<List<AyahStartTime>?> read(File file) async {
    if (!file.existsSync()) return null;
    Database? db;
    try {
      db = await openReadOnlyDatabase(file.path);
      final rows = await db.query('timings', columns: ['sura', 'ayah', 'time']);
      return [
        for (final row in rows)
          (
            surah: row['sura']! as int,
            ayah: row['ayah']! as int,
            timeMs: row['time']! as int,
          ),
      ];
    } catch (error) {
      debugPrint('QuranAppTimingDatabase: cannot read ${file.path} ($error)');
      return null;
    } finally {
      await db?.close();
    }
  }

  /// Reads every downloaded database among [reciters], by reciter id.
  static Future<Map<int, List<AyahStartTime>>> readAll(
    Directory audioRoot,
    Iterable<Reciter> reciters,
  ) async {
    final result = <int, List<AyahStartTime>>{};
    for (final reciter in reciters) {
      final file = fileFor(audioRoot, reciter);
      if (file == null) continue;
      final rows = await read(file);
      if (rows != null && rows.isNotEmpty) result[reciter.id] = rows;
    }
    return result;
  }
}
