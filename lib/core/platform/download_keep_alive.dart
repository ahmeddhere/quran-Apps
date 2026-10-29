import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Keeps the app alive while downloads run, so they carry on when the reader
/// switches to another app, locks the phone or swipes the app away.
///
/// Backed by a plain [MethodChannel] to `DownloadService` (a foreground
/// service of type `dataSync` with a progress notification), the same way
/// [VolumeKeyChannel] is: the transfers themselves stay in Dart, this only
/// stops Android from freezing or killing the process under them. Every
/// download wraps its work in [track]; the service runs while at least one is
/// in flight and stops when the last finishes. A no-op off Android.
class DownloadKeepAlive {
  DownloadKeepAlive._();

  static final DownloadKeepAlive instance = DownloadKeepAlive._();

  static const MethodChannel _channel = MethodChannel(
    'app.quran_app/downloads',
  );

  // The real host, not defaultTargetPlatform: `flutter test` reports Android
  // there, with no binding behind the channel.
  static bool get _isSupported => !kIsWeb && Platform.isAndroid;

  /// Minimum gap between notification refreshes: Android rate-limits an app
  /// that updates its notification many times a second.
  static const Duration _minInterval = Duration(milliseconds: 800);

  final Map<Object, _Task> _tasks = {};
  DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _pending;

  /// Runs [body] with the keep-alive held. [report] publishes progress as a
  /// 0–1 fraction (null = unknown); [label] says what is downloading.
  Future<T> track<T>(
    String label,
    Future<T> Function(void Function(double? fraction) report) body,
  ) async {
    unawaited(_askNotificationPermission());
    final key = Object();
    final task = _tasks[key] = _Task(label);
    _push(force: true);
    try {
      return await body((fraction) {
        task.fraction = fraction;
        _push();
      });
    } finally {
      _tasks.remove(key);
      if (_tasks.isEmpty) {
        _pending?.cancel();
        _pending = null;
        unawaited(_invoke('stop'));
      } else {
        _push(force: true);
      }
    }
  }

  bool _askedPermission = false;

  /// Android 13+ hides the progress notification until this is granted; the
  /// service keeps the downloads alive either way. Asked once, on the first
  /// download, while the app is in front.
  Future<void> _askNotificationPermission() async {
    if (!_isSupported || _askedPermission) return;
    _askedPermission = true;
    try {
      await FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('DownloadKeepAlive: notification permission ($error)');
    }
  }

  void _push({bool force = false}) {
    if (!_isSupported || _tasks.isEmpty) return;
    final wait = _minInterval - DateTime.now().difference(_lastSent);
    if (!force && wait > Duration.zero) {
      _pending ??= Timer(wait, () {
        _pending = null;
        _push(force: true);
      });
      return;
    }
    _pending?.cancel();
    _pending = null;
    _lastSent = DateTime.now();

    final tasks = _tasks.values.toList();
    final known = tasks.where((t) => t.fraction != null).toList();
    final progress = known.length == tasks.length
        ? (known.fold<double>(0, (sum, t) => sum + t.fraction!) /
                  tasks.length *
                  100)
              .round()
              .clamp(0, 100)
        : -1;
    unawaited(
      _invoke('update', {
        'title': tasks.length == 1
            ? tasks.first.label
            : 'Downloading ${tasks.length} items',
        'text': progress >= 0 ? '$progress%' : 'In progress…',
        'progress': progress,
      }),
    );
  }

  Future<void> _invoke(String method, [Object? args]) async {
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // No native side in this build (tests, other embeddings).
    } on PlatformException catch (error) {
      debugPrint('DownloadKeepAlive: $method failed ($error)');
    }
  }
}

class _Task {
  final String label;
  double? fraction;
  _Task(this.label);
}
