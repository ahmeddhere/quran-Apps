import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:path/path.dart' as p;

import '../../../core/theme/mushaf_colors.dart';
import '../../quran/domain/surah.dart';

/// The square image the system media notification and lock screen show for
/// the surah being recited: its Arabic name set inside a double-ruled
/// cartouche, the way a printed Mushaf heads every surah, in black ink on the
/// reader's own paper.
///
/// Drawn once per surah on the device (no bundled images, no font assets —
/// the name is set in the platform's own Arabic face) and kept as a PNG under
/// [directory], because the notification can only be handed a file URI.
/// Nothing here is theme-aware on purpose: Android lays its own dark scrim
/// over media artwork, and the paper is what makes it read as the Mushaf.
class NowPlayingArtwork {
  NowPlayingArtwork(this.directory);

  final Future<Directory> Function() directory;

  /// Bumped whenever the drawing below changes, so a device keeps no stale
  /// artwork from an older build.
  static const int _version = 1;
  static const double _size = 512;

  final Map<int, Future<Uri?>> _rendered = {};

  /// The artwork for [surah], rendering it the first time it is asked for.
  /// Null if it could not be drawn or written — the notification simply goes
  /// without art rather than failing.
  Future<Uri?> forSurah(Surah surah) =>
      _rendered[surah.number] ??= _load(surah).then((uri) {
        if (uri == null) _rendered.remove(surah.number);
        return uri;
      });

  Future<Uri?> _load(Surah surah) async {
    try {
      final dir = Directory(p.join((await directory()).path, 'now_playing'));
      final file = File(
        p.join(dir.path, 'surah_${surah.number}_v$_version.png'),
      );
      if (await file.exists()) return file.uri;
      await dir.create(recursive: true);
      await file.writeAsBytes(await _draw(surah.arabicName), flush: true);
      return file.uri;
    } on Object {
      return null;
    }
  }

  static Future<List<int>> _draw(String arabicName) async {
    final paper = MushafColors.light.pageBackground;
    const ink = Color(0xFF000000);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & const Size(_size, _size),
      Paint()..color = paper,
    );

    // The cartouche: a heavy outer rule and a hairline inside it, with a
    // lozenge knotting each end — the surah-header frame, reduced to lines.
    final band = Rect.fromCenter(
      center: const Offset(_size / 2, _size / 2),
      width: _size * 0.84,
      height: _size * 0.34,
    );
    final rule = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke;
    canvas
      ..drawRect(band, rule..strokeWidth = 3.5)
      ..drawRect(band.deflate(10), rule..strokeWidth = 1.25);
    for (final x in [band.left, band.right]) {
      final knot = Path()
        ..moveTo(x, band.center.dy - 18)
        ..lineTo(x + 18, band.center.dy)
        ..lineTo(x, band.center.dy + 18)
        ..lineTo(x - 18, band.center.dy)
        ..close();
      canvas
        ..drawPath(knot, Paint()..color = paper)
        ..drawPath(knot, rule..strokeWidth = 2.5);
    }

    // The name, as large as the frame's inner width allows.
    final maxWidth = band.width - 96;
    TextPainter layout(double fontSize) => TextPainter(
      text: TextSpan(
        text: arabicName,
        style: TextStyle(color: ink, fontSize: fontSize, height: 1.1),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout();
    var name = layout(104);
    if (name.width > maxWidth) {
      final fitted = 104 * maxWidth / name.width;
      name.dispose();
      name = layout(fitted);
    }
    name.paint(canvas, band.center - Offset(name.width / 2, name.height / 2));
    name.dispose();

    final picture = recorder.endRecording();
    final image = await picture.toImage(_size.toInt(), _size.toInt());
    picture.dispose();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }
}
