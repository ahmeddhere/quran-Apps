import 'dart:async';
import 'dart:io' show HttpDate;
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../quran/data/quran_image_config.dart';
import 'tafsir_timing_cipher.dart';

/// Signed GETs against one of the server's timing services —
/// `/v1/<namespace>/...` on the quran-image server (`tafsir_timings.py`).
///
/// Shared by `TafsirTimingSync` (`tafsir-timings`) and `RecitationTimingSync`
/// (`recitation-timings`): both services check the same signature, with the
/// same app key, and count requests against the same device id.
///
/// Each request carries this install's device id, the time, a fresh nonce and
/// an HMAC over them (see [TafsirTimingCipher.sign]); anything else gets a
/// plain 404. A 404 whose `Date` shows this device's clock is far off is
/// retried once with the clock corrected.
class SignedTimingClient {
  static const Duration _timeout = Duration(seconds: 30);

  /// Past this the server rejects the request's time, so the device clock is
  /// corrected from the response's `Date` header and the request retried.
  static const Duration _maxSkew = Duration(minutes: 4);

  /// Kept under its first name: changing it would make every install look
  /// like a new device to the server's daily budget.
  static const String _deviceKey = 'tafsir_timing_device_id';

  final String namespace;
  final TafsirTimingCipher cipher;
  final Uri _baseUrl;
  final http.Client _client;
  final SharedPreferences _prefs;
  final DateTime Function() _now;

  /// Fixed nonces for tests; null makes a fresh random one per request.
  final String Function()? _nonce;
  final Random _random = Random.secure();

  /// Server time minus device time, learned from a rejected request.
  Duration _clockOffset = Duration.zero;

  /// The page renderer's host, at its root. The timing services are served
  /// from the root whatever path [QuranImageConfig] carries: a build without
  /// `config/dev.json` has `/data` there, and asking `/data/v1/...` got a 404
  /// — no timings, so the gapless reciters never appeared on those phones.
  static Uri get defaultBaseUrl =>
      QuranImageConfig.dev.baseUrl.replace(path: '/');

  SignedTimingClient({
    required this.namespace,
    required this.cipher,
    required SharedPreferences prefs,
    Uri? baseUrl,
    http.Client? client,
    DateTime Function()? now,
    String Function()? nonce,
  }) : _prefs = prefs,
       _baseUrl = baseUrl ?? defaultBaseUrl,
       _client = client ?? http.Client(),
       _now = now ?? DateTime.now,
       _nonce = nonce;

  /// A random id for this install, made once — what the server counts this
  /// device's daily requests against. It identifies nothing about the user.
  String get _deviceId {
    final stored = _prefs.getString(_deviceKey);
    if (stored != null) return stored;
    final id = _hex(16);
    unawaited(_prefs.setString(_deviceKey, id));
    return id;
  }

  String _hex(int bytes) => [
    for (var i = 0; i < bytes; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  /// GETs [endpoint] (e.g. `manifest`) and returns the body with the nonce it
  /// was asked under — what a sealed response is opened with. Throws on any
  /// status but 200.
  Future<({Uint8List body, String nonce})> get(
    String endpoint, {
    bool retried = false,
  }) async {
    final device = _deviceId;
    final nonce = _nonce?.call() ?? _hex(16);
    final time = '${_now().add(_clockOffset).millisecondsSinceEpoch ~/ 1000}';
    final url = _baseUrl.replace(
      pathSegments: [
        ..._baseUrl.pathSegments.where((s) => s.isNotEmpty),
        'v1',
        namespace,
        ...endpoint.split('/'),
      ],
    );
    final http.Response response;
    try {
      response = await _client
          .get(
            url,
            headers: {
              'X-TT-Device': device,
              'X-TT-Time': time,
              'X-TT-Nonce': nonce,
              'X-TT-Sig': cipher.sign(
                endpoint: endpoint,
                device: device,
                time: time,
                nonce: nonce,
              ),
            },
          )
          .timeout(_timeout);
    } on http.ClientException {
      // Most often a kept-alive connection the server closed while it sat
      // idle (Apache drops them after 5 s, and the sync does database work
      // between the manifest and the download). Once more, on a fresh one —
      // with a fresh nonce, since the server may have seen this one.
      if (retried) rethrow;
      return get(endpoint, retried: true);
    }

    if (response.statusCode == 404 && !retried && _correctClock(response)) {
      return get(endpoint, retried: true);
    }
    if (response.statusCode != 200) {
      throw http.ClientException('status ${response.statusCode}', url);
    }
    return (body: response.bodyBytes, nonce: nonce);
  }

  /// Whether [response]'s `Date` shows this device's clock is far enough off
  /// that the server would have rejected the request's time — and if so,
  /// remembers the difference for the retry.
  bool _correctClock(http.Response response) {
    final date = response.headers['date'];
    if (date == null) return false;
    final DateTime server;
    try {
      server = HttpDate.parse(date);
    } on FormatException {
      return false;
    }
    final offset = server.difference(_now());
    if (offset.abs() < _maxSkew) return false;
    _clockOffset = offset;
    return true;
  }
}
