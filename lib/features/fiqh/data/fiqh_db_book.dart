import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/fiqh_book.dart';
import '../domain/fiqh_text.dart';

/// One book of `assets/fiqh_books.db` — see `tool/build_fiqh_db.py`. The
/// contents are read up front; a section's text (a zlib-deflated blob) is
/// read and inflated only when its page is opened.
class FiqhDbBook implements FiqhBook {
  final Database _db;
  final String _key;

  @override
  final List<FiqhEntry> entries;

  FiqhDbBook._(this._db, this._key, this.entries);

  static Future<FiqhDbBook> open(Database db, String key) async {
    final rows = await db.query(
      'section',
      columns: ['title', 'level'],
      where: 'book = ?',
      whereArgs: [key],
      orderBy: 'idx',
    );
    return FiqhDbBook._(db, key, [
      for (final row in rows)
        FiqhEntry(
          row['title']! as String,
          labelled: false,
          isHead: row['level'] == 1,
        ),
    ]);
  }

  @override
  Future<List<FiqhBlock>> blocks(int index) async {
    final rows = await _db.query(
      'section',
      columns: ['body'],
      where: 'book = ? AND idx = ?',
      whereArgs: [_key, index],
    );
    // A long commentary chapter inflates to megabytes: off the UI isolate.
    final lines = await compute(_inflate, rows.single['body']! as Uint8List);
    return [
      for (final line in lines)
        FiqhBlock(FiqhBlockKind.paragraph, [FiqhTextRun(line)]),
    ];
  }
}

List<String> _inflate(Uint8List body) => [
  for (final line in utf8.decode(zlib.decode(body)).split('\n'))
    if (line.isNotEmpty) line,
];
