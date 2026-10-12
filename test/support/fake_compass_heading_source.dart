import 'dart:async';

import 'package:quran_app/features/qibla/domain/compass_heading_source.dart';

/// A compass whose support and readings a test controls directly, including
/// simulating a device with no magnetometer ([isSupported] false).
class FakeCompassHeadingSource implements CompassHeadingSource {
  @override
  final bool isSupported;

  final _controller = StreamController<CompassReading>.broadcast();

  FakeCompassHeadingSource({this.isSupported = true});

  @override
  Stream<CompassReading> get readings =>
      isSupported ? _controller.stream : const Stream.empty();

  void emit(double? heading, {double? accuracy}) {
    _controller.add(CompassReading(heading: heading, accuracy: accuracy));
  }

  void close() => _controller.close();
}
