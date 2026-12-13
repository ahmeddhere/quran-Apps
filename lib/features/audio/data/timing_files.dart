import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../quran/data/quran_image_config.dart';

/// What a timing set belongs to — its folder under the timing files. Each
/// kind numbers its own sets with the audio catalog's ids, so Qur'an reciter 8
/// and tafsir Sheikh 8 are `quran/8` and `tafsir/8`: the folder tells them
/// apart, and a Sheikh's timings carry the same number as his audio folder
/// (`/Tafsiir/8/`).
enum TimingKind {
  /// Qur'an reciters, by catalog id (Juhany, 101 on the phone, is 51).
  quran('quran'),

  /// Qur'an tafsir Sheikhs (Sheekh Abdiqani 1, Sheikh 8).
  tafsir('tafsir'),

  /// Hadith explanations (Bukhari 1).
  hadithTafsir('hadith_tafsir');

  const TimingKind(this.folder);

  final String folder;
}

/// One set of the published manifest: one Sheikh's or reciter's timings, in
/// one file.
class PublishedTimingSet {
  final TimingKind kind;
  final int id;
  final String name;

  /// A hash of the timings, computed the same way by the publisher and the
  /// phone — so a phone that holds this version downloads nothing.
  final String version;

  const PublishedTimingSet(this.kind, this.id, this.name, this.version);
}

/// The timings and the audio catalog, as plain files on the server — one JSON
/// file per Sheikh or reciter, kept in `tool/timings/` and published by
/// `tool/publish_timings.py`:
///
///     <base>/manifest.json         {"format": 1, "sets": [{"kind": "tafsir",
///                                   "id": 8, "name": ..., "version": <sha256>,
///                                   "records": n}]}
///     <base>/<kind>/<id>.json      {"kind", "id", "name", "timings": [...]}
///     <base>/catalog.json          the audio catalog
///
/// Nothing is signed or sealed: a file is checked by the version the manifest
/// lists for it, which each sync recomputes from what it read, and a file that
/// does not match is never used — so a file replaced on the server before the
/// manifest is simply fetched again at the next launch. Every failure throws,
/// so the caller keeps what it holds.
class TimingFiles {
  static const Duration _timeout = Duration(seconds: 30);

  /// `/data/timings` on the page renderer's host — the same host as the
  /// Mushaf files, whatever path [QuranImageConfig] carries (`/data` in every
  /// build today, but the timings never move with it).
  static Uri get defaultBaseUrl =>
      QuranImageConfig.dev.baseUrl.replace(path: '/data/timings');

  final Uri _baseUrl;
  final http.Client _client;

  /// The manifest, read once per [TimingFiles] — every sync at a launch
  /// shares one request. Cleared on failure, so a later call asks again.
  Future<Map<String, PublishedTimingSet>>? _manifest;

  TimingFiles({Uri? baseUrl, http.Client? client})
    : _baseUrl = baseUrl ?? defaultBaseUrl,
      _client = client ?? http.Client();

  /// The published set [id] of [kind], or null when there is none.
  Future<PublishedTimingSet?> set(TimingKind kind, int id) async =>
      (await _sets())[_key(kind.folder, id)];

  static String _key(String folder, int id) => '$folder/$id';

  Future<Map<String, PublishedTimingSet>> _sets() {
    final pending = _manifest ??= _readManifest();
    pending.catchError((Object _) {
      if (identical(_manifest, pending)) _manifest = null;
      return const <String, PublishedTimingSet>{};
    }).ignore();
    return pending;
  }

  Future<Map<String, PublishedTimingSet>> _readManifest() async {
    final json = jsonDecode(utf8.decode(await _get(['manifest.json'])));
    if (json is! Map || json['format'] != 1 || json['sets'] is! List) {
      throw const FormatException('unsupported timing manifest');
    }
    final kinds = {for (final k in TimingKind.values) k.folder: k};
    return {
      for (final set in json['sets'] as List)
        // A kind this build does not know (fiqh, one day) is skipped.
        if (kinds[set['kind']] case final kind?)
          _key(kind.folder, set['id'] as int): PublishedTimingSet(
            kind,
            set['id'] as int,
            set['name'] as String,
            set['version'] as String,
          ),
    };
  }

  /// [set]'s timings file, decoded and checked to be its. The caller checks
  /// it is [PublishedTimingSet.version].
  Future<Map<String, Object?>> file(PublishedTimingSet set) async {
    final where = '${set.kind.folder}/${set.id}.json';
    final bytes = await _get([set.kind.folder, '${set.id}.json']);
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map<String, Object?> ||
        json['kind'] != set.kind.folder ||
        json['id'] != set.id ||
        json['timings'] is! List ||
        (json['timings'] as List).isEmpty) {
      throw FormatException('$where is not that set');
    }
    return json;
  }

  /// The audio catalog's text, as published.
  Future<String> catalog() async => utf8.decode(await _get(['catalog.json']));

  Future<Uint8List> _get(List<String> path, {bool retried = false}) async {
    final url = _baseUrl.replace(
      pathSegments: [
        ..._baseUrl.pathSegments.where((s) => s.isNotEmpty),
        ...path,
      ],
    );
    final http.Response response;
    try {
      response = await _client.get(url).timeout(_timeout);
    } on http.ClientException {
      // Most often a kept-alive connection the server closed while it sat
      // idle (Apache drops them after 5 s, and a sync does database work
      // between the manifest and a download). Once more, on a fresh one.
      if (retried) rethrow;
      return _get(path, retried: true);
    }
    if (response.statusCode != 200) {
      throw http.ClientException('status ${response.statusCode}', url);
    }
    return response.bodyBytes;
  }
}
