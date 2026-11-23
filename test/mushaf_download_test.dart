// How the Mushaf gets onto a device and is read from it — Quran Android's
// line-by-line model: one zip of line images for this device's width, one
// database of word positions, both from a static host, over a real temp
// directory and a fake host.
//
//  * which set a device uses and where the lines go (MushafWidth, LinePageGrid);
//  * the files a download writes, and a download that resumes (QuranImageClient);
//  * unpacking a zip safely (extractMushafZip);
//  * telling a whole line from a damaged one (PageAssetCache);
//  * reading word boxes (LineInfoDatabase);
//  * a whole first run, a later launch, a repair, and the ways a run fails
//    (MushafDownloadController);
//  * reading a page and repairing a missing line (MushafPageStore).
//
// A whole set is 9,060 files, and the disk is what takes the time: a first run
// writes them, reads them back to check them, and some tests do it more than
// once, which is a minute or two on a machine that scans every new file. So the
// file gets longer than the default 30 s a test is allowed.
@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/line_info_database.dart';
import 'package:quran_app/features/quran/data/mushaf_download_controller.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/mushaf_width.dart';
import 'package:quran_app/features/quran/data/mushaf_zip.dart';
import 'package:quran_app/features/quran/data/page_asset_cache.dart';
import 'package:quran_app/features/quran/data/page_raster.dart';
import 'package:quran_app/features/quran/data/quran_image_client.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_free_space_provider.dart';
import 'support/fake_png.dart';

/// The smallest set: 480 wide, lines 77 high. Small so a test writes a few KB.
const int _width = 480;
final int _lineH = MushafWidth.lineHeightFor(_width);
const LinePageGrid _grid = LinePageGrid(width: _width, ratio: 1.8);

/// A line that passes every check [PageAssetCache.lineProblem] makes: a PNG
/// signature and IHDR declaring the set's size, some body, and an IEND chunk.
Uint8List _wholeLine({int width = _width, int seed = 1}) {
  return Uint8List.fromList([
    ...fakePng(width, MushafWidth.lineHeightFor(width), [
      for (var i = 0; i < 20; i++) (seed + i) & 0xff,
    ]),
    0, 0, 0, 0, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82, // IEND
  ]);
}

/// The default whole set, zipped once: 9,060 files take seconds to encode.
Uint8List? _defaultZip;

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  files.forEach(
    (name, bytes) => archive.addFile(ArchiveFile.bytes(name, bytes)),
  );
  return Uint8List.fromList(ZipEncoder().encodeBytes(archive));
}

/// Every line of every page of the set, with [skip] left out and [damaged]
/// cut short, as `(page, line)`.
Map<String, List<int>> _lineFiles({
  int width = _width,
  Set<(int, int)> skip = const {},
  Set<(int, int)> damaged = const {},
  bool withMarker = true,
}) => {
  for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++)
    for (var line = 1; line <= MushafWidth.linesPerPage; line++)
      if (!skip.contains((page, line)))
        'lines_$width/$page/$line.png': damaged.contains((page, line))
            ? _wholeLine(width: width).sublist(0, 40) // cut short
            : _wholeLine(width: width, seed: page + line),
  if (withMarker) 'lines_$width/.v1': const <int>[],
};

/// A SQLite file like `lineinfo_<W>.db`, returned as bytes.
Future<Uint8List> _lineInfoDb(
  Directory scratch, {
  bool withWordPosition = true,
}) async {
  final file = File(p.join(scratch.path, 'lineinfo_build.db'));
  if (file.existsSync()) file.deleteSync();
  final db = await databaseFactoryFfi.openDatabase(file.path);
  await db.execute('''
    CREATE TABLE glyphs(
      glyph_id int not null, page_number int not null, line_number int not null,
      sura_number int not null, ayah_number int not null, position int not null,
      min_x int not null, max_x int not null, min_y int not null,
      max_y int not null,
      ${withWordPosition ? 'word_position int not null default 0,' : ''}
      primary key(glyph_id))''');
  await db.execute(
    'CREATE TABLE line_slots(page_number int not null, line_number int not '
    'null, slot int not null, primary key(page_number, line_number))',
  );
  // Page 1 has eight lines, in the middle rows: line n sits in row n + 3.
  for (var line = 1; line <= 8; line++) {
    await db.insert('line_slots', {
      'page_number': 1,
      'line_number': line,
      'slot': line + 3,
    });
  }
  for (var line = 1; line <= 15; line++) {
    await db.insert('line_slots', {
      'page_number': 2,
      'line_number': line,
      'slot': line - 1,
    });
  }
  // Page 1: line 2 holds ayah 1:1's words (position 1, 2, then the roundel 3)
  // and a pause mark that is a glyph but not a word.
  final rows = [
    [1, 1, 2, 1, 1, 1, 200, 300, 10, 60, 1],
    [2, 1, 2, 1, 1, 2, 100, 190, 10, 60, 2],
    [3, 1, 2, 1, 1, 3, 60, 90, 10, 60, 0],
    [4, 2, 3, 2, 1, 1, 10, 30, 20, 70, 1],
  ];
  for (final r in rows) {
    await db.execute(
      'INSERT INTO glyphs(glyph_id,page_number,line_number,sura_number,'
      'ayah_number,position,min_x,max_x,min_y,max_y'
      '${withWordPosition ? ',word_position' : ''}) VALUES '
      '(${List.filled(withWordPosition ? 11 : 10, '?').join(',')})',
      withWordPosition ? r : r.sublist(0, 10),
    );
  }
  await db.close();
  return file.readAsBytesSync();
}

/// A static host serving [files] by path, honouring `Range`, and able to drop
/// a connection part-way through.
class _Host {
  final Map<String, Uint8List> files = {};
  final List<String> requests = [];
  final List<String?> ranges = [];

  /// Paths whose first response is cut after this many bytes.
  final Map<String, int> dropAfter = {};
  final Set<String> _dropped = {};

  bool honourRange = true;
  bool offline = false;

  /// Every path answers 404.
  bool missingEverything = false;

  /// `Last-Modified` per path, answered to a HEAD — which is kept apart in
  /// [heads], so [requests] stays what was downloaded.
  final Map<String, DateTime> lastModified = {};
  final List<String> heads = [];

  http.Client get client => MockClient.streaming((request, _) async {
    final path = request.url.path;
    if (request.method == 'HEAD') {
      heads.add(path);
      if (offline) throw const SocketException('offline');
      final bytes = missingEverything ? null : files[path];
      if (bytes == null) {
        return http.StreamedResponse(const Stream.empty(), 404);
      }
      final date = lastModified[path];
      return http.StreamedResponse(
        const Stream.empty(),
        200,
        headers: {
          'content-length': '${bytes.length}',
          if (date != null) 'last-modified': HttpDate.format(date),
        },
      );
    }
    requests.add(path);
    final range = request.headers['Range'];
    ranges.add(range);
    if (offline) throw const SocketException('offline');
    final bytes = missingEverything ? null : files[path];
    if (bytes == null) {
      return http.StreamedResponse(const Stream.empty(), 404);
    }
    var start = 0;
    var status = 200;
    if (range != null && honourRange) {
      start = int.parse(range.substring('bytes='.length).split('-').first);
      status = 206;
    }
    final body = bytes.sublist(start);
    final cut = dropAfter[path];
    if (cut != null && _dropped.add(path)) {
      Stream<List<int>> broken() async* {
        yield body.sublist(0, cut);
        throw const SocketException('connection reset');
      }

      return http.StreamedResponse(
        broken(),
        status,
        contentLength: body.length,
      );
    }
    return http.StreamedResponse(
      Stream.value(body),
      status,
      contentLength: body.length,
    );
  });
}

QuranImageClient _clientFor(_Host host) => QuranImageClient(
  baseUrl: Uri.parse('http://host/data'),
  client: host.client,
  retryWait: Duration.zero,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory scratch;
  late PageAssetCache cache;
  setUp(() {
    scratch = Directory.systemTemp.createTempSync('mushaf_download');
    cache = PageAssetCache(
      root: Directory(p.join(scratch.path, 'mushaf')),
      width: _width,
    );
  });
  tearDown(() {
    if (scratch.existsSync()) scratch.deleteSync(recursive: true);
  });

  /// A host that has everything for the 320 set.
  Future<_Host> fullHost({
    Map<String, List<int>>? lines,
    Uint8List? lineInfo,
  }) async {
    final host = _Host();
    host.files['/data/1441/zips/lines_$_width.zip'] = lines == null
        ? (_defaultZip ??= _zip(_lineFiles()))
        : _zip(lines);
    host.files['/data/1441/databases/lineinfo/lineinfo_$_width.zip'] = _zip({
      'lineinfo_$_width.db': lineInfo ?? await _lineInfoDb(scratch),
    });
    return host;
  }

  MushafDownloadController controllerFor(
    _Host host, {
    FakeFreeSpaceProvider? freeSpace,
    Duration autoRetry = Duration.zero,
  }) => MushafDownloadController(
    store: MushafPageStore.test(
      client: _clientFor(host),
      cache: cache,
      supportDir: scratch,
    ),
    freeSpace: freeSpace,
    autoRetryBackoff: autoRetry,
  );

  Future<void> settle(
    bool Function() done, {
    Duration timeout = const Duration(seconds: 150),
  }) async {
    final end = DateTime.now().add(timeout);
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('condition not met in $timeout');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  // ---- which set, and where the lines go ----------------------------------- #

  group('MushafWidth', () {
    test('picks the smallest set at least as wide as the screen', () {
      const cases = <(double, int)>[
        (240, 378),
        (378, 378),
        (379, 483),
        (480, 483),
        (483, 483),
        (484, 546),
        (540, 546),
        (546, 546),
        (547, 735),
        (720, 735),
        (735, 735),
        (736, 903),
        (800, 903), // Galaxy Tab A9, 800 x 1340
        (903, 903),
        (904, 1092),
        (1080, 1092), // Galaxy A14, 1080 x 2408
        (1092, 1092),
        (1093, 1449),
        (1440, 1449),
        (2000, 1449),
      ];
      for (final (shortest, width) in cases) {
        expect(
          MushafWidth.forShortestSide(shortest),
          width,
          reason: '$shortest',
        );
      }
    });

    test('line images are 174 : 1080 whatever the set', () {
      expect(MushafWidth.lineHeightFor(1440), 232); // Quran Android's 1441 set
      expect(MushafWidth.lineHeightFor(1080), 174);
      expect(MushafWidth.lineHeightFor(720), 116);
      expect(MushafWidth.lineHeightFor(480), 77);
      for (final width in MushafWidth.buckets) {
        expect(
          MushafWidth.lineHeightFor(width) / width,
          closeTo(174 / 1080, 0.006),
          reason: '$width',
        );
      }
    });

    test(
      'every width divides by 21, so the script is the same size in each',
      () {
        // The server sets the script at int(width / 21) whole points: exactly a
        // twenty-first of the width only when 21 divides it.
        for (final width in MushafWidth.buckets) {
          expect(width % 21, 0, reason: '$width');
        }
      },
    );

    test(
      'the widths are ascending, so the first one that fits is smallest',
      () {
        expect([...MushafWidth.buckets]..sort(), MushafWidth.buckets);
      },
    );

    test('a page is as tall as the window allows, within limits', () {
      expect(MushafWidth.pageRatioFor(1.2), MushafWidth.minPageRatio);
      expect(MushafWidth.pageRatioFor(1.8), 1.8);
      expect(MushafWidth.pageRatioFor(3.0), MushafWidth.maxPageRatio);
      expect(MushafWidth.pageRatioFor(double.nan), MushafWidth.minPageRatio);
    });
  });

  group('LinePageGrid', () {
    test('spreads the fifteen rows from the top to the last line bottom', () {
      expect(_grid.height, (_width * 1.8).floor());
      expect(_grid.slotTop(0), 0);
      expect(_grid.slotTop(14) + _grid.lineHeight, closeTo(_grid.height, 1));
      for (var slot = 1; slot < MushafWidth.linesPerPage; slot++) {
        expect(_grid.slotTop(slot), greaterThan(_grid.slotTop(slot - 1)));
      }
    });

    test(
      'a taller page moves the lines apart and leaves them the same size',
      () {
        const tall = LinePageGrid(width: _width, ratio: 2.1);
        expect(tall.lineHeight, _grid.lineHeight);
        expect(tall.slotTop(7), greaterThan(_grid.slotTop(7)));
      },
    );
  });

  // ---- URLs --------------------------------------------------------------- #

  group('QuranImageClient URLs', () {
    test('are the layout Quran Android downloads from', () {
      final c = QuranImageClient(baseUrl: Uri.parse('https://h/data'));
      expect(c.zipUrl(1080).toString(), 'https://h/data/1441/zips/lines_1080.zip');
      expect(
        c.lineInfoUrl(1080).toString(),
        'https://h/data/1441/databases/lineinfo/lineinfo_1080.zip',
      );
      expect(
        c.patchUrl(1080, 8).toString(),
        'https://h/data/1441/patches/v8/patch_lines_1080_v8.zip',
      );
      expect(
        c.lineUrl(1080, 6, 3).toString(),
        'https://h/data/1441/lines_1080/6/3.png',
      );
    });

    test('keep the path prefix of the base, with or without a slash', () {
      for (final base in ['https://h/a/b', 'https://h/a/b/']) {
        final c = QuranImageClient(baseUrl: Uri.parse(base));
        expect(c.zipUrl(480).path, '/a/b/1441/zips/lines_480.zip');
      }
      expect(
        QuranImageClient(baseUrl: Uri.parse('https://h')).zipUrl(480).path,
        '/1441/zips/lines_480.zip',
      );
    });
  });

  // ---- downloading -------------------------------------------------------- #

  group('QuranImageClient.download', () {
    final body = Uint8List.fromList(List.generate(5000, (i) => i % 251));

    test('writes the file and leaves no .part', () async {
      final host = _Host()..files['/data/f.bin'] = body;
      final target = File(p.join(scratch.path, 'f.bin'));
      await _clientFor(
        host,
      ).download(Uri.parse('http://host/data/f.bin'), target);
      expect(target.readAsBytesSync(), body);
      expect(File('${target.path}.part').existsSync(), isFalse);
    });

    test('resumes with a Range request after a dropped connection', () async {
      final host = _Host()
        ..files['/data/f.bin'] = body
        ..dropAfter['/data/f.bin'] = 1800;
      final target = File(p.join(scratch.path, 'f.bin'));
      await _clientFor(
        host,
      ).download(Uri.parse('http://host/data/f.bin'), target);
      expect(target.readAsBytesSync(), body, reason: 'byte for byte');
      expect(host.ranges.first, isNull);
      expect(host.ranges.last, 'bytes=1800-', reason: 'continued, not redone');
    });

    test('starts over when the host ignores Range', () async {
      final host = _Host()
        ..files['/data/f.bin'] = body
        ..honourRange = false;
      final target = File(p.join(scratch.path, 'f.bin'));
      File('${target.path}.part')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(700, 9));
      await _clientFor(
        host,
      ).download(Uri.parse('http://host/data/f.bin'), target);
      // Appending a whole file to the 700 bytes already there would corrupt it.
      expect(target.readAsBytesSync(), body);
    });

    test('does not retry a file the host does not have', () async {
      final host = _Host();
      await expectLater(
        _clientFor(host).download(
          Uri.parse('http://host/data/none.zip'),
          File(p.join(scratch.path, 'none.zip')),
        ),
        throwsA(
          isA<QuranImageException>().having(
            (e) => e.notFound,
            'notFound',
            true,
          ),
        ),
      );
      expect(host.requests, hasLength(1));
    });

    test('retries a connection that keeps failing, then gives up', () async {
      final host = _Host()..offline = true;
      await expectLater(
        _clientFor(host).download(
          Uri.parse('http://host/data/f.bin'),
          File(p.join(scratch.path, 'f.bin')),
        ),
        throwsA(isA<QuranImageException>()),
      );
      expect(host.requests, hasLength(QuranImageClient.attempts));
    });

    test('lets onTotal refuse before anything is written', () async {
      final host = _Host()..files['/data/f.bin'] = body;
      final target = File(p.join(scratch.path, 'f.bin'));
      await expectLater(
        _clientFor(host).download(
          Uri.parse('http://host/data/f.bin'),
          target,
          onTotal: (total) async {
            expect(total, body.length);
            throw const QuranImageException('full', fatal: true);
          },
        ),
        throwsA(
          isA<QuranImageException>().having((e) => e.fatal, 'fatal', true),
        ),
      );
      expect(host.requests, hasLength(1), reason: 'a full disk is not retried');
      expect(File('${target.path}.part').existsSync(), isFalse);
    });
  });

  // ---- unzipping ---------------------------------------------------------- #

  group('extractMushafZip', () {
    test('writes every file and reports progress', () async {
      final zip = File(p.join(scratch.path, 'a.zip'))
        ..writeAsBytesSync(
          _zip({
            'width_1/a.png': [1],
            'width_1/b.png': [2],
          }),
        );
      final seen = <(int, int)>[];
      await extractMushafZip(
        zip,
        Directory(p.join(scratch.path, 'out')),
        onProgress: (done, total) => seen.add((done, total)),
      );
      expect(
        File(p.join(scratch.path, 'out/width_1/a.png')).readAsBytesSync(),
        [1],
      );
      expect(
        File(p.join(scratch.path, 'out/width_1/b.png')).readAsBytesSync(),
        [2],
      );
      expect(seen.last.$1, seen.last.$2);
    });

    test('refuses an entry that would land outside the destination', () async {
      final zip = File(p.join(scratch.path, 'evil.zip'))
        ..writeAsBytesSync(
          _zip({
            '../evil.txt': [9],
          }),
        );
      await expectLater(
        extractMushafZip(zip, Directory(p.join(scratch.path, 'out'))),
        throwsA(isA<FormatException>()),
      );
      expect(File(p.join(scratch.path, 'evil.txt')).existsSync(), isFalse);
    });

    test('refuses a zip with more files than any set has', () async {
      final zip = File(p.join(scratch.path, 'many.zip'))
        ..writeAsBytesSync(
          _zip({
            for (var i = 0; i < 20; i++) 'f$i': [1],
          }),
        );
      await expectLater(
        extractMushafZip(
          zip,
          Directory(p.join(scratch.path, 'out')),
          maxFiles: 10,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  // ---- whole or damaged lines --------------------------------------------- #

  group('PageAssetCache', () {
    test('reads the size from a PNG header', () {
      expect(PageAssetCache.pngSize(_wholeLine()), (_width, _lineH));
      expect(PageAssetCache.pngSize([1, 2, 3]), isNull);
    });

    test('knows its own files', () {
      expect(cache.lineHeight, _lineH);
      expect(
        cache.lineFile(6, 3).path,
        p.join(scratch.path, 'mushaf', 'lines_$_width', '6', '3.png'),
      );
      expect(
        cache.lineInfoFile.path,
        p.join(scratch.path, 'mushaf', 'databases', 'lineinfo_$_width.db'),
      );
    });

    test('version 1 needs no marker; later versions do', () async {
      expect(cache.hasVersion(1), isTrue, reason: "Quran Android's isVersion");
      expect(cache.hasVersion(2), isFalse);
      await cache.markVersion(2);
      expect(cache.hasVersion(2), isTrue);
    });

    test('a whole line has nothing wrong with it', () async {
      await cache.writeLine(7, 4, _wholeLine());
      expect(await cache.lineProblem(7, 4), isNull);
    });

    test('says what is wrong with a line that is not whole', () async {
      expect(await cache.lineProblem(1, 1), 'missing');

      await cache.writeLine(2, 1, _wholeLine(width: 720)); // another width's
      expect(await cache.lineProblem(2, 1), contains('not ${_width}x$_lineH'));

      await cache.writeLine(3, 1, _wholeLine().sublist(0, 60)); // cut short
      expect(await cache.lineProblem(3, 1), contains('truncated'));

      await cache.writeLine(4, 1, Uint8List.fromList(List.filled(100, 0)));
      expect(await cache.lineProblem(4, 1), 'not a PNG');
    });

    test('lists every line that is missing or damaged', () async {
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
        for (var line = 1; line <= MushafWidth.linesPerPage; line++) {
          if (page == 10 && line == 2) continue;
          await cache.writeLine(
            page,
            line,
            page == 30 && line == 15
                ? _wholeLine().sublist(0, 60)
                : _wholeLine(),
          );
        }
      }
      final problems = await cache.findProblems();
      expect(problems.keys.toSet(), {(10, 2), (30, 15)});
      expect(cache.hasEveryLineFile, isFalse);
    });

    test('a line written half way is never taken for a line', () async {
      await cache.writeLine(5, 5, _wholeLine());
      expect(File('${cache.lineFile(5, 5).path}.tmp').existsSync(), isFalse);
    });
  });

  // ---- word boxes --------------------------------------------------------- #

  group('LineInfoDatabase', () {
    test(
      'turns glyph rows into word boxes on the grid, word and glyph apart',
      () async {
        final file = File(p.join(scratch.path, 'a.db'))
          ..writeAsBytesSync(await _lineInfoDb(scratch));
        final db = await LineInfoDatabase.open(file, grid: _grid);
        final layout = await db.layoutFor(1);
        await db.close();

        expect(layout.width, _width);
        expect(layout.height, _grid.height);
        expect(layout.wordBboxes, hasLength(3));
        // Right to left along the line: the first word is the rightmost.
        final first = layout.wordBboxes.first;
        expect(
          (
            first.lineNumber,
            first.suraNumber,
            first.ayahNumber,
            first.wordPosition,
          ),
          (2, 1, 1, 1),
        );
        // Line 2 of page 1 is in row 5; y is the row's top plus the glyph's own.
        final top = _grid.slotTop(5);
        expect(
          (first.minX, first.maxX, first.minY, first.maxY),
          (200, 300, top + 10, top + 60),
        );
        expect(layout.wordBboxes.last.wordPosition, 0, reason: 'the roundel');
        expect(layout.inkExtent, isNull, reason: 'no ink: labels sit in bands');
      },
    );

    test('a different page shape moves the boxes with their lines', () async {
      final file = File(p.join(scratch.path, 'a.db'))
        ..writeAsBytesSync(await _lineInfoDb(scratch));
      const tall = LinePageGrid(width: _width, ratio: 2.1);
      final short = await LineInfoDatabase.open(file, grid: _grid);
      final high = await LineInfoDatabase.open(file, grid: tall);
      final a = (await short.layoutFor(2)).wordBboxes.single;
      final b = (await high.layoutFor(2)).wordBboxes.single;
      await short.close();
      await high.close();
      expect(a.minX, b.minX);
      expect(b.minY - a.minY, tall.slotTop(2) - _grid.slotTop(2));
      expect(b.maxY - b.minY, a.maxY - a.minY, reason: 'same size box');
    });

    test('has a count to check a set against', () async {
      final file = File(p.join(scratch.path, 'a.db'))
        ..writeAsBytesSync(await _lineInfoDb(scratch));
      final db = await LineInfoDatabase.open(file, grid: _grid);
      expect(await db.glyphCount(), 4);
      await db.close();
    });
  });

  // ---- a run -------------------------------------------------------------- #

  group('MushafDownloadController', () {
    test('a first run downloads, unpacks, verifies and completes', () async {
      final host = await fullHost();
      final controller = controllerFor(host);
      final statuses = <MushafDownloadStatus>[];
      controller.addListener(() {
        if (statuses.isEmpty || statuses.last != controller.status) {
          statuses.add(controller.status);
        }
      });
      await settle(() => controller.isComplete);

      expect(statuses, contains(MushafDownloadStatus.downloading));
      expect(statuses, contains(MushafDownloadStatus.verifying));
      expect(statuses.last, MushafDownloadStatus.complete);
      expect(controller.percent, 100);
      expect(cache.hasEveryLineFile, isTrue);
      expect(await cache.findProblems(), isEmpty);
      expect(cache.hasLineInfo, isTrue);
      expect(File(p.join(cache.linesDir.path, '.v1')).existsSync(), isTrue);
      expect(cache.zipFile.existsSync(), isFalse, reason: 'the zip is deleted');
      expect(File('${cache.zipFile.path}.part').existsSync(), isFalse);
      expect(
        host.requests,
        containsAll([
          '/data/1441/zips/lines_$_width.zip',
          '/data/1441/databases/lineinfo/lineinfo_$_width.zip',
        ]),
      );
      controller.dispose();
    });

    test(
      'a later launch finds everything and asks the host for nothing',
      () async {
        final host = await fullHost();
        var controller = controllerFor(host);
        await settle(() => controller.isComplete);
        controller.dispose();

        final again = _Host()..offline = true;
        controller = controllerFor(again);
        await settle(() => controller.isComplete);
        expect(
          again.requests,
          isEmpty,
          reason: 'offline is fine once it is all there',
        );
        controller.dispose();
      },
    );

    test('a set the host republishes replaces the one on the device, '
        'behind the reader', () async {
      final zipPath = '/data/1441/zips/lines_$_width.zip';
      final host = await fullHost();
      host.lastModified[zipPath] = DateTime.utc(2026, 1, 5);
      var controller = controllerFor(host);
      await settle(() => controller.isComplete);
      controller.dispose();
      expect(cache.recordedPublishedAt, DateTime.utc(2026, 1, 5));

      // Same host date: the next launch downloads nothing.
      host.requests.clear();
      controller = controllerFor(host);
      await settle(() => controller.isComplete);
      await controller.checkForUpdate();
      expect(host.requests, isEmpty);
      controller.dispose();

      // A fixed set at the same address, newer.
      host.files[zipPath] = _zip(_lineFiles());
      host.lastModified[zipPath] = DateTime.utc(2026, 2, 5);
      host.requests.clear();
      controller = controllerFor(host);
      await settle(() => controller.isComplete);
      await controller.checkForUpdate();
      expect(host.requests, contains(zipPath));
      expect(cache.recordedPublishedAt, DateTime.utc(2026, 2, 5));
      expect(cache.hasEveryLineFile, isTrue);
      expect(await cache.findProblems(), isEmpty);
      expect(cache.staging.root.existsSync(), isFalse);
      controller.dispose();
    });

    test('a newer set that does not arrive leaves the old one', () async {
      final zipPath = '/data/1441/zips/lines_$_width.zip';
      final host = await fullHost();
      host.lastModified[zipPath] = DateTime.utc(2026, 1, 5);
      var controller = controllerFor(host);
      await settle(() => controller.isComplete);
      controller.dispose();

      host.lastModified[zipPath] = DateTime.utc(2026, 2, 5);
      host.files[zipPath] = Uint8List.fromList(List.filled(64, 7));
      controller = controllerFor(host);
      await settle(() => controller.isComplete);
      await controller.checkForUpdate();
      expect(cache.recordedPublishedAt, DateTime.utc(2026, 1, 5));
      expect(cache.hasEveryLineFile, isTrue);
      expect(await cache.findProblems(), isEmpty);
      controller.dispose();
    });

    test('a download that drops resumes and still finishes', () async {
      final host = await fullHost()
        ..dropAfter['/data/1441/zips/lines_$_width.zip'] = 3000;
      final controller = controllerFor(host);
      await settle(() => controller.isComplete);
      expect(
        host.ranges.any((r) => r != null && r.startsWith('bytes=3000')),
        isTrue,
      );
      expect(await cache.findProblems(), isEmpty);
      controller.dispose();
    });

    test('repairs the few lines that came damaged, one by one', () async {
      const bad = {(5, 3), (6, 7)};
      const gone = {(7, 1)};
      final host = await fullHost(
        lines: _lineFiles(damaged: bad, skip: gone),
      );
      for (final (page, line) in {...bad, ...gone}) {
        host.files['/data/1441/lines_$_width/$page/$line.png'] = _wholeLine(
          seed: page,
        );
      }
      final controller = controllerFor(host);
      await settle(() => controller.isComplete);

      expect(await cache.findProblems(), isEmpty);
      for (final (page, line) in {...bad, ...gone}) {
        expect(host.requests, contains('/data/1441/lines_$_width/$page/$line.png'));
      }
      controller.dispose();
    });

    test('fails when a line cannot be repaired', () async {
      final host = await fullHost(lines: _lineFiles(damaged: {(5, 2)}));
      // The single-line file is not there either.
      final controller = controllerFor(host);
      await settle(() => controller.status == MushafDownloadStatus.failed);
      expect(controller.isComplete, isFalse);
      controller.dispose();
    });

    test('a set that is mostly wrong is cleared, and not downloaded again on '
        'a timer', () async {
      // A zip of another width's lines: every line is the wrong size.
      final host = await fullHost(
        lines: {
          for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++)
            for (var line = 1; line <= MushafWidth.linesPerPage; line++)
              'lines_$_width/$page/$line.png': _wholeLine(width: 720),
        },
      );
      final controller = controllerFor(
        host,
        autoRetry: const Duration(milliseconds: 20),
      );
      await settle(() => controller.status == MushafDownloadStatus.failed);
      expect(cache.linesDir.existsSync(), isFalse, reason: 'cleared');

      final before = host.requests.length;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(host.requests.length, before, reason: 'no 93 MB retry loop');
      controller.dispose();
    });

    test('offline: fails, then retries itself when the host returns', () async {
      final host = await fullHost()
        ..offline = true;
      final controller = controllerFor(
        host,
        autoRetry: const Duration(milliseconds: 30),
      );
      await settle(() => controller.status == MushafDownloadStatus.failed);

      host.offline = false;
      await settle(() => controller.isComplete);
      expect(await cache.findProblems(), isEmpty);
      controller.dispose();
    });

    test('Retry by hand resumes a failed run', () async {
      final host = await fullHost()
        ..offline = true;
      final controller = controllerFor(host);
      await settle(() => controller.status == MushafDownloadStatus.failed);

      host.offline = false;
      await controller.start();
      expect(controller.isComplete, isTrue);
      controller.dispose();
    });

    test('a full disk fails without downloading a byte', () async {
      final host = await fullHost();
      final controller = controllerFor(
        host,
        freeSpace: FakeFreeSpaceProvider(1000),
      );
      await settle(() => controller.status == MushafDownloadStatus.failed);
      expect(cache.linesDir.existsSync(), isFalse);
      expect(
        host.requests.where((r) => r.endsWith('lines_$_width.zip')),
        hasLength(1),
        reason: 'refused on the first response, never retried',
      );
      controller.dispose();
    });

    test('plenty of space: the download goes ahead', () async {
      final host = await fullHost();
      final controller = controllerFor(
        host,
        freeSpace: FakeFreeSpaceProvider(1 << 40),
      );
      await settle(() => controller.isComplete);
      controller.dispose();
    });

    test(
      'a zip that will not unpack is deleted, and the next run works',
      () async {
        final host = await fullHost();
        host.files['/data/1441/zips/lines_$_width.zip'] = Uint8List.fromList(
          List.filled(500, 7),
        );
        final controller = controllerFor(host);
        await settle(() => controller.status == MushafDownloadStatus.failed);
        expect(cache.zipFile.existsSync(), isFalse);
        expect(File('${cache.zipFile.path}.part').existsSync(), isFalse);

        host.files['/data/1441/zips/lines_$_width.zip'] = _zip(_lineFiles());
        await controller.start();
        expect(controller.isComplete, isTrue);
        controller.dispose();
      },
    );

    test('a damaged word database is fetched again', () async {
      final host = await fullHost();
      cache.lineInfoFile
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(200, 3)); // not a SQLite file
      final controller = controllerFor(host);
      await settle(() => controller.isComplete);
      final db = await LineInfoDatabase.open(cache.lineInfoFile, grid: _grid);
      expect(await db.glyphCount(), 4);
      await db.close();
      controller.dispose();
    });

    test('progress only ever moves forward', () async {
      final host = await fullHost();
      final controller = controllerFor(host);
      var last = 0;
      var backwards = false;
      controller.addListener(() {
        if (controller.status == MushafDownloadStatus.downloading) {
          if (controller.downloadedPages < last) backwards = true;
          last = controller.downloadedPages;
        }
      });
      await settle(() => controller.isComplete);
      expect(backwards, isFalse);
      controller.dispose();
    });
  });

  // ---- reading a page ----------------------------------------------------- #

  group('MushafPageStore', () {
    /// A real, decodable PNG of exactly a line's size, made by the engine.
    Future<Uint8List> realLine(WidgetTester tester) async {
      final bytes = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawRect(
          const ui.Rect.fromLTWH(0, 0, 40, 40),
          ui.Paint()..color = const ui.Color(0xFF000000),
        );
        final image = await recorder.endRecording().toImage(_width, _lineH);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      return bytes!;
    }

    Future<void> writeWholePage(Uint8List png, int page) async {
      for (var line = 1; line <= MushafWidth.linesPerPage; line++) {
        await cache.writeLine(page, line, png);
      }
    }

    testWidgets('reads a page and its word boxes from disk', (tester) async {
      final png = await realLine(tester);
      await tester.runAsync(() async {
        await writeWholePage(png, 1);
        cache.lineInfoFile
          ..createSync(recursive: true)
          ..writeAsBytesSync(await _lineInfoDb(scratch));
        final store = MushafPageStore.test(
          client: _clientFor(_Host()..offline = true),
          cache: cache,
          pageRatio: 1.8,
        );
        final page = await store.render(1);
        expect(
          (page.raster as LinePageRaster).lines,
          hasLength(MushafWidth.linesPerPage),
        );
        expect(page.raster.width, _width);
        expect(page.raster.height, _grid.height);
        expect(page.layout.wordBboxes, hasLength(3));
        expect(page.aspectRatio, closeTo(1 / 1.8, 0.002));

        // In memory now: synchronous, and its layout is there too.
        expect(store.renderedOrNull(1), same(page));
        expect(store.layoutOf(1), same(page.layout));
        expect(store.aspectRatioOf(300), closeTo(_width / _grid.height, 1e-9));
        expect(
          store.narrowestAspectRatio,
          closeTo(_width / _grid.height, 1e-9),
        );
        store.trimMemory();
        expect(store.renderedOrNull(1), isNull);
        await store.reloadFromDisk();
      });
    });

    testWidgets('a missing line is fetched on its own and kept', (
      tester,
    ) async {
      final png = await realLine(tester);
      await tester.runAsync(() async {
        for (var line = 1; line <= MushafWidth.linesPerPage; line++) {
          if (line != 9) await cache.writeLine(9, line, png);
        }
        final host = _Host()..files['/data/1441/lines_$_width/9/9.png'] = png;
        final store = MushafPageStore.test(
          client: _clientFor(host),
          cache: cache,
        );
        final page = await store.render(9);
        expect(
          (page.raster as LinePageRaster).lines,
          hasLength(MushafWidth.linesPerPage),
        );
        expect(
          cache.hasLine(9, 9),
          isTrue,
          reason: 'written where the zip would',
        );
        expect(await cache.lineProblem(9, 9), isNull);
        expect(host.requests, ['/data/1441/lines_$_width/9/9.png']);

        // Drawn without word boxes rather than not at all when the word
        // database is not there.
        expect(page.layout.wordBboxes, isEmpty);
      });
    });

    testWidgets('a damaged line on disk is replaced from the host', (
      tester,
    ) async {
      final png = await realLine(tester);
      await tester.runAsync(() async {
        for (var line = 1; line <= MushafWidth.linesPerPage; line++) {
          await cache.writeLine(
            4,
            line,
            line == 6 ? Uint8List.fromList(List.filled(80, 1)) : png,
          );
        }
        final host = _Host()..files['/data/1441/lines_$_width/4/6.png'] = png;
        final store = MushafPageStore.test(
          client: _clientFor(host),
          cache: cache,
        );
        await store.render(4);
        expect(
          await cache.lineProblem(4, 6),
          isNull,
          reason: 'repaired on disk',
        );
      });
    });

    testWidgets('refuses a line from the host that is the wrong size', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final host = _Host()
          ..files['/data/1441/lines_$_width/2/1.png'] = _wholeLine(width: 720);
        final store = MushafPageStore.test(
          client: _clientFor(host),
          cache: cache,
        );
        await expectLater(store.render(2), throwsA(isA<QuranImageException>()));
        expect(cache.hasLine(2, 1), isFalse);
      });
    });

    test('an unconfigured store reads nothing and says so', () async {
      final store = MushafPageStore.unavailable();
      expect(store.isConfigured, isFalse);
      await expectLater(store.render(1), throwsA(isA<QuranImageException>()));
    });
  });
}
