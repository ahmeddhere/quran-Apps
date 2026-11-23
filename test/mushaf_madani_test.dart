// The Madani 1441 Mushaf — the page type a reader can choose besides the
// classic set every install has: one image per page and an `ayahinfo`
// database, downloaded only when chosen.
//
//  * which width a device takes, and telling a whole page from a damaged one
//    (PageImageSet);
//  * word boxes in page pixels (AyahInfoDatabase);
//  * switching the reader's pages, and refusing to switch to a set that is not
//    whole (MushafPageStore.usePageType);
//  * a whole download, a cancelled one and one with no connection
//    (MushafEditionDownloader);
//  * the Page Type screen.
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/ayah_info_database.dart';
import 'package:quran_app/features/quran/data/mushaf_edition_downloader.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/page_asset_cache.dart';
import 'package:quran_app/features/quran/data/page_image_set.dart';
import 'package:quran_app/features/quran/data/page_raster.dart';
import 'package:quran_app/features/quran/data/quran_image_client.dart';
import 'package:quran_app/features/settings/domain/mushaf_page_type.dart';
import 'package:quran_app/features/settings/domain/reading_preferences_repository.dart';
import 'package:quran_app/features/settings/domain/scrolling_mode.dart';
import 'package:quran_app/features/settings/presentation/mushaf_page_type_screen.dart';
import 'package:quran_app/features/settings/presentation/reading_preferences_provider.dart';
import 'package:quran_app/l10n/app_localizations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_png.dart';

/// The narrowest Madani set; small so a whole set is a few hundred KB.
const int _width = 370;
const int _height = 674;

/// A page that passes [PageImageSet.pageProblem]: a PNG of the set's width,
/// whole to its IEND chunk. Not decodable — for the download, which only
/// checks.
Uint8List _checkedPage({int width = _width, int height = _height}) =>
    Uint8List.fromList([
      ...fakePng(width, height, List.filled(16, 7)),
      0, 0, 0, 0, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82, // IEND
    ]);

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  files.forEach(
    (name, bytes) => archive.addFile(ArchiveFile.bytes(name, bytes)),
  );
  return Uint8List.fromList(ZipEncoder().encodeBytes(archive));
}

/// `ayahinfo_<W>.db` as bytes: page 1 line 2 holds ayah 1:1, boxes in page
/// pixels.
Future<Uint8List> _ayahInfoDb(Directory scratch) async {
  final file = File(p.join(scratch.path, 'ayahinfo_build.db'));
  if (file.existsSync()) file.deleteSync();
  final db = await databaseFactoryFfi.openDatabase(file.path);
  await db.execute('''
    CREATE TABLE glyphs(
      glyph_id int not null, page_number int not null, line_number int not null,
      sura_number int not null, ayah_number int not null, position int not null,
      min_x int not null, max_x int not null, min_y int not null,
      max_y int not null, word_position int not null default 0,
      primary key(glyph_id))''');
  for (final row in [
    [1, 1, 2, 1, 1, 1, 200, 300, 260, 300, 1],
    [2, 1, 2, 1, 1, 2, 100, 190, 255, 305, 2],
  ]) {
    await db.insert('glyphs', {
      for (final (i, column) in [
        'glyph_id',
        'page_number',
        'line_number',
        'sura_number',
        'ayah_number',
        'position',
        'min_x',
        'max_x',
        'min_y',
        'max_y',
        'word_position',
      ].indexed)
        column: row[i],
    });
  }
  await db.close();
  return file.readAsBytes();
}

/// A static host serving files by path; can be told to be offline.
class _Host {
  final Map<String, Uint8List> files = {};
  final List<String> requested = [];
  bool offline = false;

  /// When the host says it last changed every file (`Last-Modified`).
  DateTime published = DateTime.utc(2026, 11, 3, 8);

  http.Client get client => MockClient.streaming((request, _) async {
    if (request.method == 'GET') requested.add(request.url.path);
    if (offline) throw const SocketException('offline');
    final bytes = files[request.url.path];
    if (bytes == null) return http.StreamedResponse(const Stream.empty(), 404);
    return http.StreamedResponse(
      request.method == 'HEAD' ? const Stream.empty() : Stream.value(bytes),
      200,
      contentLength: bytes.length,
      headers: {
        'content-length': '${bytes.length}',
        'last-modified': HttpDate.format(published),
      },
    );
  });
}

QuranImageClient _clientFor(_Host host) => QuranImageClient(
  baseUrl: Uri.parse('http://host/data'),
  client: host.client,
  retryWait: Duration.zero,
);

/// A store over [supportDir] whose Madani width is pinned to [_width].
MushafPageStore _store(_Host host, Directory supportDir) {
  final root = Directory(p.join(supportDir.path, 'mushaf_1441'))
    ..createSync(recursive: true);
  File(p.join(root.path, 'width')).writeAsStringSync('$_width');
  return MushafPageStore.test(
    client: _clientFor(host),
    cache: PageAssetCache(
      root: Directory(p.join(supportDir.path, 'mushaf')),
      width: 378,
    ),
    supportDir: supportDir,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory scratch;
  setUp(() => scratch = Directory.systemTemp.createTempSync('mushaf_madani'));
  tearDown(() {
    if (scratch.existsSync()) scratch.deleteSync(recursive: true);
  });

  group('PageImageSet', () {
    test('a screen takes the narrowest set it would not have to stretch more '
        'than 5 %', () {
      expect(PageImageSet.forShortestSide(320), 370);
      expect(PageImageSet.forShortestSide(720), 740);
      // 1080 fits 1088; 1140 is within 5 % of it.
      expect(PageImageSet.forShortestSide(1080), 1088);
      expect(PageImageSet.forShortestSide(1140), 1088);
      expect(PageImageSet.forShortestSide(1200), 1458);
      expect(PageImageSet.forShortestSide(4000), 1458);
    });

    test('a set of a retired width is still read, never chosen anew', () async {
      await PageImageSet(root: scratch, width: 1443).pinWidth();
      expect(PageImageSet.pinnedWidth(scratch), 1443);
      expect(PageImageSet(root: scratch, width: 1443).isCurrent, isFalse);
      expect(PageImageSet.widths, isNot(contains(1443)));
    });

    test('replacing a retired set puts the new width in its place', () async {
      final old = PageImageSet(root: scratch, width: 1443);
      await old.pagesDir.create(recursive: true);
      old.pageFile(1).writeAsBytesSync(const [1]);
      await old.databasesDir.create(recursive: true);
      old.ayahInfoFile.writeAsBytesSync(const [1]);
      await old.pinWidth();

      final next = PageImageSet(root: old.staging.root, width: _width);
      await next.pagesDir.create(recursive: true);
      next.pageFile(1).writeAsBytesSync(const [2]);
      await next.databasesDir.create(recursive: true);
      next.ayahInfoFile.writeAsBytesSync(const [2]);

      await old.replaceWith(next);

      final placed = PageImageSet(root: scratch, width: _width);
      expect(PageImageSet.pinnedWidth(scratch), _width);
      expect(placed.pageFile(1).readAsBytesSync(), const [2]);
      expect(placed.ayahInfoFile.readAsBytesSync(), const [2]);
      expect(old.pagesDir.existsSync(), isFalse);
      expect(old.ayahInfoFile.existsSync(), isFalse);
      expect(next.root.existsSync(), isFalse);
    });

    test('tells a whole page from a missing, cut or wrong-width one', () async {
      final set = PageImageSet(root: scratch, width: _width);
      await set.pagesDir.create(recursive: true);
      set.pageFile(1).writeAsBytesSync(_checkedPage());
      set.pageFile(2).writeAsBytesSync(_checkedPage().sublist(0, 40));
      set.pageFile(3).writeAsBytesSync(_checkedPage(width: 481));

      expect(
        set.pageFile(7).path,
        endsWith('width_370${p.separator}page007.png'),
      );
      expect(await set.pageProblem(1), isNull);
      expect(await set.pageProblem(2), isNotNull);
      expect(await set.pageProblem(3), contains('481'));
      expect(await set.pageProblem(4), 'missing');
      expect(await set.pageHeight(), _height);
      expect(set.isInstalled, isFalse);
    });

    test('remembers the width it downloaded', () async {
      expect(PageImageSet.pinnedWidth(scratch), isNull);
      await PageImageSet(root: scratch, width: 802).pinWidth();
      expect(PageImageSet.pinnedWidth(scratch), 802);
    });
  });

  test('AyahInfoDatabase gives word boxes in page pixels, in reading '
      'order', () async {
    final file = File(p.join(scratch.path, 'ayahinfo.db'))
      ..writeAsBytesSync(await _ayahInfoDb(scratch));
    final db = await AyahInfoDatabase.open(file);
    final layout = await db.layoutFor(1, width: 321, height: 674);
    await db.close();

    expect(layout.width, 321);
    expect(layout.height, 674);
    expect([for (final b in layout.wordBboxes) b.wordPosition], [1, 2]);
    expect(layout.wordBboxes.first.minY, 260);
    expect(layout.wordBboxes.first.maxY, 300);
  });

  group('MushafPageStore', () {
    Future<Uint8List> realPage(WidgetTester tester) async {
      final bytes = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawRect(
          const ui.Rect.fromLTWH(10, 10, 40, 40),
          ui.Paint()..color = const ui.Color(0xFF000000),
        );
        final image = await recorder.endRecording().toImage(_width, _height);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      return bytes!;
    }

    testWidgets('will not switch to a Madani set that is not whole', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final store = _store(_Host(), scratch);
        expect(await store.usePageType(MushafPageType.madani), isFalse);
        expect(store.pageType, MushafPageType.classic);
        store.dispose();
      });
    });

    testWidgets('reads a Madani page and its words, at the page\'s own '
        'shape, and switches back', (tester) async {
      final png = await realPage(tester);
      await tester.runAsync(() async {
        final store = _store(_Host()..offline = true, scratch);
        final set = store.madaniSet!;
        expect(set.width, _width);
        await set.pagesDir.create(recursive: true);
        set.pageFile(1).writeAsBytesSync(png);
        set.ayahInfoFile
          ..createSync(recursive: true)
          ..writeAsBytesSync(await _ayahInfoDb(scratch));
        await set.markVerified();

        var notified = 0;
        store.addListener(() => notified++);
        expect(await store.usePageType(MushafPageType.madani), isTrue);
        expect(store.pageType, MushafPageType.madani);
        expect(notified, 1);
        expect(store.aspectRatioOf(1), closeTo(_width / _height, 1e-9));

        final page = await store.render(1);
        expect(page.raster, isA<WholePageRaster>());
        expect(page.raster.width, _width);
        expect(page.raster.height, _height);
        expect(page.layout.wordBboxes, hasLength(2));
        expect(store.layoutOf(1)?.wordBboxes.first.minY, 260);

        expect(await store.usePageType(MushafPageType.classic), isTrue);
        expect(store.layoutOf(1), isNull, reason: 'the other set\'s pages go');
        store.dispose();
      });
    });
  });

  group('MushafEditionDownloader', () {
    Future<_Host> fullHost({int height = _height}) async {
      final host = _Host();
      host.files['/data/1439/zips/images_$_width.zip'] = _zip({
        for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++)
          'width_$_width/page${page.toString().padLeft(3, '0')}.png':
              _checkedPage(height: height),
        'width_$_width/.v1': const <int>[],
      });
      host.files['/data/1439/databases/ayahinfo/ayahinfo_$_width.zip'] = _zip({
        'ayahinfo_$_width.db': await _ayahInfoDb(scratch),
      });
      return host;
    }

    testWidgets('downloads, unpacks and checks the whole set, then says it is '
        'installed', (tester) async {
      await tester.runAsync(() async {
        final host = await fullHost();
        final store = _store(host, scratch);
        final downloader = MushafEditionDownloader(store: store);
        expect(downloader.status, MushafEditionStatus.absent);

        await downloader.loadSize();
        expect(downloader.sizeBytes, greaterThan(0));

        final seen = <MushafEditionStatus>{};
        downloader.addListener(() => seen.add(downloader.status));
        await downloader.start();

        expect(downloader.status, MushafEditionStatus.installed);
        expect(
          seen,
          containsAll([
            MushafEditionStatus.downloading,
            MushafEditionStatus.verifying,
            MushafEditionStatus.installed,
          ]),
        );
        final set = store.madaniSet!;
        expect(set.isInstalled, isTrue);
        expect(await set.findProblems(), isEmpty);
        expect(set.zipFile.existsSync(), isFalse, reason: 'zip removed');
        expect(PageImageSet.pinnedWidth(set.root), _width);
        // And a new downloader on the next launch knows without asking.
        expect(MushafEditionDownloader(store: store).isInstalled, isTrue);
        downloader.dispose();
        store.dispose();
      });
    });

    testWidgets('a set that already has pages gets the missing ones as '
        'single files, never the zip', (tester) async {
      await tester.runAsync(() async {
        final host = await fullHost();
        const missing = {7, 300, 604};
        for (final page in missing) {
          host.files['/data/1439/$_width/'
                  'page${page.toString().padLeft(3, '0')}.png'] =
              _checkedPage();
        }
        final store = _store(host, scratch);
        final set = store.madaniSet!;
        await set.pagesDir.create(recursive: true);
        for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
          if (!missing.contains(page)) {
            set.pageFile(page).writeAsBytesSync(_checkedPage());
          }
        }

        final downloader = MushafEditionDownloader(store: store);
        await downloader.start();

        expect(downloader.status, MushafEditionStatus.installed);
        expect(
          host.requested.where((path) => path.contains('/zips/')),
          isEmpty,
          reason: 'no zip for a few pages',
        );
        expect(
          host.requested.where((path) => path.contains('/1439/$_width/')).toSet(),
          {
            for (final page in missing)
              '/data/1439/$_width/'
                  'page${page.toString().padLeft(3, '0')}.png',
          },
        );
        expect(await set.findProblems(), isEmpty);
        downloader.dispose();
        store.dispose();
      });
    });

    testWidgets('a first download is the zip, not page files', (tester) async {
      await tester.runAsync(() async {
        final host = await fullHost();
        final store = _store(host, scratch);
        final downloader = MushafEditionDownloader(store: store);
        await downloader.start();
        expect(downloader.status, MushafEditionStatus.installed);
        expect(host.requested, contains('/data/1439/zips/images_$_width.zip'));
        expect(
          host.requested.where((path) => path.contains('/1439/$_width/')),
          isEmpty,
        );
        downloader.dispose();
        store.dispose();
      });
    });

    testWidgets('with no connection it fails, and is not installed', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final store = _store(_Host()..offline = true, scratch);
        final downloader = MushafEditionDownloader(store: store);
        await downloader.start();
        expect(downloader.status, MushafEditionStatus.failed);
        expect(store.madaniSet!.isInstalled, isFalse);
        downloader.dispose();
        store.dispose();
      });
    });

    /// A whole set of [height]-tall pages already on the device, checked.
    Future<PageImageSet> installed(
      MushafPageStore store, {
      required int height,
    }) async {
      final set = store.madaniSet!;
      await set.pagesDir.create(recursive: true);
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
        set.pageFile(page).writeAsBytesSync(_checkedPage(height: height));
      }
      set.ayahInfoFile
        ..createSync(recursive: true)
        ..writeAsBytesSync(await _ayahInfoDb(scratch));
      await set.markVerified();
      return set;
    }

    testWidgets('a first download remembers when the host published it', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final host = await fullHost();
        final store = _store(host, scratch);
        final downloader = MushafEditionDownloader(store: store);
        await downloader.start();
        expect(store.madaniSet!.publishedAt, host.published);
        downloader.dispose();
        store.dispose();
      });
    });

    testWidgets('a set the host has republished since is downloaded beside '
        'the old one and put in its place', (tester) async {
      await tester.runAsync(() async {
        // The new print: pages of another height, published today.
        final host = await fullHost(height: 700);
        final store = _store(host, scratch);
        // Downloaded before the device kept the host's date: only the moment
        // it was checked, last year, is known.
        final old = await installed(store, height: _height);
        File(
          p.join(old.pagesDir.path, '.verified'),
        ).setLastModifiedSync(DateTime.utc(2025));
        expect(await old.pageHeight(), _height);

        final downloader = MushafEditionDownloader(store: store);
        expect(downloader.isInstalled, isTrue);
        var notified = 0;
        store.addListener(() => notified++);
        final seenUpdating = <bool>{};
        downloader.addListener(() => seenUpdating.add(downloader.isUpdating));
        await downloader.checkForUpdate();

        expect(seenUpdating, contains(true));
        expect(downloader.isUpdating, isFalse);
        expect(downloader.updateFailed, isFalse);
        expect(downloader.isInstalled, isTrue, reason: 'readable throughout');
        final set = store.madaniSet!;
        expect(await set.pageHeight(), 700, reason: 'the new print');
        expect(await set.findProblems(), isEmpty);
        expect(set.isInstalled, isTrue);
        expect(set.publishedAt, host.published);
        expect(set.staging.root.existsSync(), isFalse, reason: 'swapped in');
        expect(notified, greaterThan(0), reason: 'the reader redraws');

        // Asked again, the host has nothing newer.
        host.requested.clear();
        await downloader.checkForUpdate();
        expect(host.requested, isEmpty);
        downloader.dispose();
        store.dispose();
      });
    });

    testWidgets('a set as new as the host\'s is left alone', (tester) async {
      await tester.runAsync(() async {
        final host = await fullHost(height: 700);
        final store = _store(host, scratch);
        final set = await installed(store, height: _height);
        await set.recordPublished(host.published);

        final downloader = MushafEditionDownloader(store: store);
        await downloader.checkForUpdate();
        expect(host.requested, isEmpty, reason: 'only asked, with HEAD');
        expect(await set.pageHeight(), _height);
        downloader.dispose();
        store.dispose();
      });
    });

    testWidgets('an update with no connection keeps the old set', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final host = await fullHost(height: 700);
        final store = _store(host, scratch);
        final set = await installed(store, height: _height);
        await set.recordPublished(DateTime.utc(2025));
        // Answers HEAD, but what arrives is not a zip.
        host.files['/data/1439/zips/images_$_width.zip'] = Uint8List(0);

        final downloader = MushafEditionDownloader(store: store);
        await downloader.checkForUpdate();
        expect(downloader.updateFailed, isTrue);
        expect(downloader.isInstalled, isTrue);
        expect(await set.pageHeight(), _height);
        expect(await set.findProblems(), isEmpty);
        downloader.dispose();
        store.dispose();
      });
    });

    testWidgets('a cancelled run goes back to not downloaded', (tester) async {
      await tester.runAsync(() async {
        final store = _store(await fullHost(), scratch);
        final downloader = MushafEditionDownloader(store: store);
        final run = downloader.start();
        downloader.cancel();
        await run;
        expect(downloader.status, MushafEditionStatus.absent);
        expect(store.madaniSet!.isInstalled, isFalse);
        downloader.dispose();
        store.dispose();
      });
    });
  });

  group('the Page Type screen', () {
    Future<_MemoryPreferences> pump(
      WidgetTester tester, {
      required MushafEditionDownloader downloader,
      MushafPageStore? store,
      MushafPageType inUse = MushafPageType.classic,
    }) async {
      final preferences = _MemoryPreferences()..pageType = inUse;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<MushafPageStore>.value(
              value: store ?? MushafPageStore.unavailable(),
            ),
            ChangeNotifierProvider<MushafEditionDownloader>.value(
              value: downloader,
            ),
            ChangeNotifierProvider(
              create: (_) => ReadingPreferencesProvider(
                preferences,
                initialPageType: inUse,
                initialShowPageInfo: true,
                initialDisplayMarkerPopups: true,
                initialHighlightBookmarks: true,
                initialVolumeKeyNavigation: false,
                initialScrollingMode: ScrollingMode.values.first,
                initialAutoScrollSpeed: 1,
              ),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            // The reader, with the Page Type screen opened over it.
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MushafPageTypeScreen(),
                    ),
                  ),
                  child: const Text('reader'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('reader'));
      await tester.pumpAndSettle();
      return preferences;
    }

    ButtonStyleButton action(WidgetTester tester) => tester
        .widget<ButtonStyleButton>(find.byKey(const Key('page-type-action')));

    testWidgets('one Mushaf per screen: the one in use is shown first, '
        'marked, and its button has nothing to do', (tester) async {
      await pump(
        tester,
        downloader: MushafEditionDownloader(
          store: MushafPageStore.unavailable(),
        ),
      );

      expect(find.text('Page Type'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('page-type-row-classic')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('page-type-row-madani')), findsNothing);
      // Named in the switch and in the panel below the page.
      expect(find.text('Classic Mushaf'), findsNWidgets(2));
      expect(find.text('Madani Mushaf'), findsOneWidget);
      expect(action(tester).onPressed, isNull);
      expect(find.text('In use'), findsOneWidget);
    });

    testWidgets('the switch turns to the Madani page, which offers to '
        'download it', (tester) async {
      await pump(
        tester,
        downloader: MushafEditionDownloader(
          store: MushafPageStore.unavailable(),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('page-type-switch-madani')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('page-type-row-madani')),
        findsOneWidget,
      );
      expect(action(tester).onPressed, isNotNull);
      expect(
        find.descendant(
          of: find.byKey(const Key('page-type-action')),
          matching: find.text('Download'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('choosing a Mushaf that is ready switches to it and goes '
        'straight back to reading', (tester) async {
      final store = _SwitchingStore();
      final preferences = await pump(
        tester,
        store: store,
        downloader: _InstalledDownloader(store),
      );

      await tester.tap(find.byKey(const ValueKey('page-type-switch-madani')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('page-type-action')),
          matching: find.text('Use this Mushaf'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('page-type-action')));
      await tester.pumpAndSettle();

      expect(store.switchedTo, MushafPageType.madani);
      expect(preferences.pageType, MushafPageType.madani);
      expect(find.byType(MushafPageTypeScreen), findsNothing);
      expect(find.text('reader'), findsOneWidget);
    });
  });

  group('inkFilter', () {
    // Applies a 5x4 colour matrix to one opaque colour, as the GPU would.
    List<double> apply(List<double> m, List<double> rgb) => [
      for (var row = 0; row < 3; row++)
        (m[row * 5] * rgb[0] +
                m[row * 5 + 1] * rgb[1] +
                m[row * 5 + 2] * rgb[2] +
                m[row * 5 + 3] * 255 +
                m[row * 5 + 4])
            .clamp(0, 255),
    ];

    List<double> matrixOf(ColorFilter filter) {
      // ColorFilter.matrix keeps its values; read them back through toString.
      final numbers = RegExp(r'-?\d+(\.\d+)?(e-?\d+)?')
          .allMatches(filter.toString().split('matrix').last)
          .map((m) => double.parse(m.group(0)!))
          .toList();
      return numbers.sublist(numbers.length - 20);
    }

    test('a plain page is tinted whole', () {
      final filter = inkFilter(const _Plain(), const Color(0xFF223344));
      expect(
        filter,
        const ColorFilter.mode(Color(0xFF223344), BlendMode.srcIn),
      );
    });

    test('a coloured page keeps its green: black becomes the ink, green stays '
        'green', () {
      const nightInk = Color(0xFFE6E0D0);
      final m = matrixOf(inkFilter(_Coloured(), nightInk));
      final black = apply(m, [0, 0, 0]);
      expect(black[0], closeTo(0xE6, 1));
      expect(black[1], closeTo(0xE0, 1));
      final green = apply(m, [40, 110, 40]);
      expect(green[1], greaterThan(green[0]), reason: 'still green');
      expect(green[1], greaterThan(green[2]), reason: 'still green');
    });

    // The ayah marker of the 1441 print: a dark-blue number on a pale-blue disc.
    const number = [16.0, 72.0, 165.0];
    const disc = [214.0, 230.0, 246.0];
    double light(List<double> c) =>
        0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];

    test('at night the ayah number can still be told from its disc', () {
      final m = matrixOf(inkFilter(_Coloured(), const Color(0xFFE6E0D0)));
      final lit = apply(m, number);
      final ground = apply(m, disc);
      expect(
        light(lit) - light(ground),
        greaterThan(80),
        reason: 'the pale disc goes dark behind a lighter number',
      );
      final text = apply(m, [20, 20, 20]);
      expect(text[0], closeTo(0xE6, 24), reason: 'the text is still the ink');
    });

    test('at night the 1439 marker — black digits on a pale-blue disc in a '
        'blue ring — reads light on dark, still blue', () {
      final m = matrixOf(inkFilter(_Coloured(), const Color(0xFFF7F4EA)));
      final digits = apply(m, [16, 16, 16]);
      final paleDisc = apply(m, [184, 216, 248]);
      final ring = apply(m, [0, 80, 192]);
      expect(light(digits) - light(paleDisc), greaterThan(150));
      expect(light(paleDisc), lessThan(60), reason: 'the disc is dark');
      expect(paleDisc[2], greaterThan(paleDisc[0]), reason: 'and blue');
      expect(ring[2], greaterThan(ring[0]), reason: 'the ring stays blue');
      expect(light(ring) - light(paleDisc), greaterThan(80));
    });

    test('by day the ayah number stays blue', () {
      final m = matrixOf(inkFilter(_Coloured(), const Color(0xFF1A1A1A)));
      final lit = apply(m, number);
      expect(lit[2] - lit[0], greaterThan(100), reason: 'still blue');
      expect(light(apply(m, disc)) - light(lit), greaterThan(80));
    });
  });
}

class _Plain implements PageRaster {
  const _Plain();

  @override
  double get width => 1;
  @override
  double get height => 1;
  @override
  bool get isColoured => false;
  @override
  void paint(ui.Canvas canvas, ui.Rect dst, ui.Paint paint) {}
}

class _Coloured extends _Plain {
  @override
  bool get isColoured => true;
}

/// Preferences that live only in memory, for the screen test.
class _MemoryPreferences implements ReadingPreferencesRepository {
  MushafPageType pageType = MushafPageType.classic;

  @override
  MushafPageType getPageType() => pageType;

  @override
  Future<void> setPageType(MushafPageType type) async => pageType = type;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

/// A store that records the Mushaf it is switched to.
class _SwitchingStore extends MushafPageStore {
  _SwitchingStore() : super.unavailable();

  MushafPageType? switchedTo;

  @override
  Future<bool> usePageType(MushafPageType type) async {
    switchedTo = type;
    return true;
  }
}

/// A downloader whose Madani Mushaf is already on the device.
class _InstalledDownloader extends MushafEditionDownloader {
  _InstalledDownloader(MushafPageStore store) : super(store: store);

  @override
  bool get isInstalled => true;
}
