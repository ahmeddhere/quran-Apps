import 'dart:async';
import 'dart:isolate';

import 'package:flutter/services.dart' show RootIsolateToken;
import 'package:mushaf_render/mushaf_render.dart';
import 'package:sqlite3/sqlite3.dart';

/// Lays a Mushaf page out on a dedicated background isolate, so
/// [PageLayoutEngine.layout] -- synchronous, DB-backed Dart with no natural
/// yield point -- never runs on the UI isolate.
///
/// Called from there instead, it runs with no preceding `await`: the very
/// first thing the calling `async` function does, before the UI isolate ever
/// gets a chance to build and paint the frame that would show a loading
/// badge. On a page with many words that's tens of milliseconds of the
/// single UI thread doing DB reads and glyph-metric arithmetic instead of
/// building frames or dispatching gestures -- which reads as a dropped
/// frame, or a badge that never gets the chance to appear before the whole
/// page is already back. Run here, none of that touches the UI isolate at
/// all; it stays free to paint the badge immediately and keep handling
/// scrolling and gestures elsewhere in the reader while this isolate works.
///
/// Rasterizing the layout into pixels stays on the UI isolate (see
/// `MushafPageStore._render`) rather than also moving here: it needs
/// `dart:ui` font loading, which in turn needs the platform channel that
/// only the UI isolate's full Flutter binding has a working answer for.
/// What actually blocks the UI isolate there -- the per-glyph paint loop --
/// is fixed at the source instead, by making that loop yield periodically
/// (see `mushaf_render`'s `PageRenderer`).
///
/// One isolate is spawned and kept for the app's session (see [spawn]) --
/// not a fresh one per page -- so repeat requests skip the isolate-startup
/// and database-open cost paid once at construction.
class PageRenderWorker {
  late final SendPort _commands;
  final ReceivePort _responses;
  final Map<int, Completer<PageLayout>> _pending = <int, Completer<PageLayout>>{};
  int _nextRequestId = 0;

  PageRenderWorker._(this._responses);

  /// Spawns the worker isolate and waits for it to open its own handle onto
  /// the render database at [dbPath] -- which must already exist; this does
  /// not copy the bundled asset out the way `MushafRenderer.open` does, so
  /// call this only after that copy has completed.
  static Future<PageRenderWorker> spawn({required String dbPath}) async {
    // Only the root isolate can read its own token; capturing it here and
    // handing it to the worker is what would let the worker use platform
    // channels too, if it ever needed to -- it doesn't today (see the class
    // doc), but failing fast here if this isn't the root isolate is cheap
    // insurance against a future addition assuming otherwise.
    final rootIsolateToken = RootIsolateToken.instance;
    if (rootIsolateToken == null) {
      throw StateError('PageRenderWorker.spawn must be called from the root isolate');
    }

    final responses = ReceivePort();
    final worker = PageRenderWorker._(responses);
    final ready = Completer<SendPort>();

    responses.listen((Object? message) {
      if (message is SendPort) {
        if (!ready.isCompleted) ready.complete(message);
      } else if (message is _LayoutResponse) {
        worker._handleResponse(message);
      }
    });

    await Isolate.spawn(
      _workerMain,
      _WorkerInit(replyPort: responses.sendPort, dbPath: dbPath),
      debugName: 'mushaf-page-layout',
    );

    worker._commands = await ready.future;
    return worker;
  }

  void _handleResponse(_LayoutResponse message) {
    final completer = _pending.remove(message.id);
    if (completer == null) return;
    final error = message.errorMessage;
    if (error != null) {
      completer.completeError(StateError(error));
    } else {
      completer.complete(message.layout!);
    }
  }

  /// Lays [pageNumber] out at [width] pixels.
  Future<PageLayout> layout(int pageNumber, double width) {
    final id = _nextRequestId++;
    final completer = Completer<PageLayout>();
    _pending[id] = completer;
    _commands.send(_LayoutRequest(id: id, pageNumber: pageNumber, width: width));
    return completer.future;
  }

  /// Ends the worker isolate. Nothing enqueued after this completes.
  void dispose() {
    _commands.send(const _Shutdown());
    _responses.close();
  }
}

class _WorkerInit {
  final SendPort replyPort;
  final String dbPath;
  const _WorkerInit({required this.replyPort, required this.dbPath});
}

class _LayoutRequest {
  final int id;
  final int pageNumber;
  final double width;
  const _LayoutRequest({required this.id, required this.pageNumber, required this.width});
}

class _LayoutResponse {
  final int id;
  final PageLayout? layout;
  final String? errorMessage;
  const _LayoutResponse({required this.id, this.layout, this.errorMessage});
}

class _Shutdown {
  const _Shutdown();
}

/// Runs for the isolate's whole life: opens one database handle and reuses
/// it for every request, exiting only once [PageRenderWorker.dispose] sends
/// the shutdown message.
void _workerMain(_WorkerInit init) {
  final db = QuranReferenceDb(sqlite3.open(init.dbPath, mode: OpenMode.readOnly));
  final engine = PageLayoutEngine(db);

  final commands = ReceivePort();
  init.replyPort.send(commands.sendPort);

  commands.listen((Object? message) {
    if (message is _Shutdown) {
      commands.close();
      db.close();
      return;
    }
    if (message is! _LayoutRequest) return;
    try {
      final layout = engine.layout(message.pageNumber, message.width);
      init.replyPort.send(_LayoutResponse(id: message.id, layout: layout));
    } on Object catch (error) {
      init.replyPort.send(_LayoutResponse(id: message.id, errorMessage: error.toString()));
    }
  });
}
