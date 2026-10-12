import 'package:flutter_compass/flutter_compass.dart';

import '../domain/compass_heading_source.dart';

/// Real [CompassHeadingSource], backed by `package:flutter_compass` — the
/// only place in the Qibla feature that talks to the magnetometer plugin.
class FlutterCompassHeadingSource implements CompassHeadingSource {
  /// `FlutterCompass.events` is null on a device with no magnetometer (and
  /// on web) — read once at construction since the plugin itself never
  /// changes its mind mid-session.
  final Stream<CompassEvent>? _events = FlutterCompass.events;

  @override
  bool get isSupported => _events != null;

  @override
  Stream<CompassReading> get readings {
    final events = _events;
    if (events == null) return const Stream.empty();
    return events.map(
      (event) =>
          CompassReading(heading: event.heading, accuracy: event.accuracy),
    );
  }
}
