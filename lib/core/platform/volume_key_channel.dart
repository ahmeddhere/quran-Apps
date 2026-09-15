import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Which way a volume key was pressed.
enum VolumeKeyDirection { up, down }

/// Bridges the device's physical volume keys to Dart, for the reader's
/// "Volume key navigation" preference.
///
/// Backed by a plain [MethodChannel] rather than a published plugin: the
/// only two platforms with a volume key to intercept are Android and iOS,
/// each needs a few lines of platform code to claim the button before the
/// system volume UI does, and pulling in a whole package for that would be
/// more than the feature needs. Windows, web and any other platform simply
/// have no channel behind them, so [setEnabled] and the key stream below are
/// quiet no-ops there rather than a [MissingPluginException] the reader would
/// have to guard against.
class VolumeKeyChannel {
  VolumeKeyChannel._();

  static final VolumeKeyChannel instance = VolumeKeyChannel._();

  static const MethodChannel _channel = MethodChannel(
    'app.quran_app/volume_keys',
  );

  /// True on the only two platforms a volume key exists to intercept.
  static bool get _isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final StreamController<VolumeKeyDirection> _presses =
      StreamController<VolumeKeyDirection>.broadcast();

  bool _listening = false;

  /// A volume key was pressed while [setEnabled] was last called with `true`.
  Stream<VolumeKeyDirection> get onPress => _presses.stream;

  /// Claims (or releases) the volume keys.
  ///
  /// While enabled, the platform side consumes `KEYCODE_VOLUME_UP`/`_DOWN`
  /// (Android) or the hardware volume buttons (iOS) itself — the system
  /// volume no longer changes — and reports each press through [onPress]
  /// instead. Safe to call repeatedly with the same value, and a no-op on a
  /// platform with nothing behind the channel.
  Future<void> setEnabled({required bool enabled}) async {
    if (!_isSupported) return;
    _listening = enabled;
    _channel.setMethodCallHandler(enabled ? _handleCall : null);
    try {
      await _channel.invokeMethod<void>('setEnabled', enabled);
    } on MissingPluginException {
      // No native side wired up for this build (e.g. running on a platform
      // whose embedding was not given the handler). The reader still works —
      // the keys simply keep their normal system behaviour.
    }
  }

  Future<void> _handleCall(MethodCall call) async {
    if (!_listening || call.method != 'onVolumeKey') return;
    final direction = call.arguments == 'up'
        ? VolumeKeyDirection.up
        : VolumeKeyDirection.down;
    _presses.add(direction);
  }
}
