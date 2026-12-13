import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// The one place the app decides which audio format to ask a server for.
///
/// Rule, for every audio source (Quran tilawa, Tafsiir, Hadith, Adkar):
///
/// 1. **Opus first** — about half the size of MP3 at the same quality — on
///    every platform that can play it (not iOS/macOS: AVPlayer has no
///    Ogg/Opus).
/// 2. Then the format the catalog lists for that file (its *declared*
///    format: `.mp3` for most, `.ogg` for Musnad Ahmad).
/// 3. Then the other common formats ([fallbacks]), only reached when even the
///    declared file is missing.
///
/// A format is only moved past on a 404, so exactly one file is fetched and
/// cached per item — never an Opus *and* an MP3 copy.
///
/// The cached file keeps the item's catalog name (e.g. `0001.mp3`) whatever
/// format arrived: every caller keys its downloads by that name, and the
/// Android player (ExoPlayer) identifies the container from the bytes, not
/// the extension, so an Opus file saved as `.mp3` plays, seeks and shows in
/// the notification / Android Auto exactly like an MP3.
///
/// Sources whose catalog already says which formats exist (quranicaudio's
/// gapless reciters carry an `opusBaseUrl`) use [playsOpus] directly instead
/// of probing — see `surahAudioFormatFor`.
class AudioFormatPolicy {
  const AudioFormatPolicy._();

  static const String opus = 'opus';

  /// Formats tried after Opus and the declared format, in order.
  static const List<String> fallbacks = ['mp3', 'm4a', 'aac', 'ogg'];

  /// After this many 404s for one undeclared format in one server folder,
  /// with no hit, that folder is skipped for that format until the app
  /// restarts — so a folder with no Opus at all costs a few wasted requests,
  /// not one per file. A single hit clears it.
  static const int missesBeforeSkip = 3;

  @visibleForTesting
  static bool? debugPlaysOpusOverride;

  /// Whether this platform's player can decode Opus.
  static bool get playsOpus =>
      debugPlaysOpusOverride ??
      (!kIsWeb &&
          defaultTargetPlatform != TargetPlatform.iOS &&
          defaultTargetPlatform != TargetPlatform.macOS);

  /// Extensions to try for a file the catalog lists as [declared], in order.
  static List<String> extensionsFor(String declared, {bool? playsOpus}) {
    final opusOk = playsOpus ?? AudioFormatPolicy.playsOpus;
    final d = declared.toLowerCase();
    final seen = <String>{};
    return [
      for (final e in [if (opusOk) opus, if (d.isNotEmpty) d, ...fallbacks])
        if (seen.add(e)) e,
    ];
  }

  /// The extension of [url]'s last path segment, lower-case, or '' if none.
  static String extensionOf(Uri url) {
    final segments = url.pathSegments;
    if (segments.isEmpty) return '';
    final name = segments.last;
    final dot = name.lastIndexOf('.');
    return dot <= 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  /// [url] with its file extension replaced by [extension].
  static Uri withExtension(Uri url, String extension) {
    final segments = url.pathSegments;
    if (segments.isEmpty) return url;
    final name = segments.last;
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return url;
    return url.replace(
      pathSegments: [
        ...segments.take(segments.length - 1),
        '${name.substring(0, dot)}.$extension',
      ],
    );
  }

  /// Every URL to try for one file, in priority order, given its
  /// declared-format [urls] (one per server alias, in their own order).
  ///
  /// For each format of [extensionsFor] each alias is listed; a format a
  /// folder is known to lack this session ([AudioFormatAvailability]) is left
  /// out, except the declared one, which is always tried.
  static List<Uri> candidatesFor(
    List<Uri> urls, {
    bool? playsOpus,
    AudioFormatAvailability? availability,
  }) {
    if (urls.isEmpty) return urls;
    final known = availability ?? AudioFormatAvailability.instance;
    final declared = extensionOf(urls.first);
    if (declared.isEmpty) return urls;
    return [
      for (final ext in extensionsFor(declared, playsOpus: playsOpus))
        for (final url in urls)
          if (ext == declared)
            url
          else if (!known.isKnownMissing(withExtension(url, ext)))
            withExtension(url, ext),
    ];
  }

  /// Records what the server answered for [url], so later lookups in the
  /// same folder skip a format it does not have.
  static void record(
    Uri url,
    int statusCode, {
    AudioFormatAvailability? availability,
  }) {
    final known = availability ?? AudioFormatAvailability.instance;
    if (statusCode == 404) {
      known.recordMissing(url);
    } else if (statusCode == 200 || statusCode == 206) {
      known.recordFound(url);
    }
  }

  /// For a file played straight from the network (Adkar streams): Opus when
  /// the server has it — checked with a one-byte ranged GET — else the
  /// declared [url]. Any probe failure (offline, timeout) also gives [url],
  /// so the player reports the failure it always did.
  static Future<Uri> resolveStream(
    Uri url, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 6),
    bool? playsOpus,
    AudioFormatAvailability? availability,
  }) async {
    final known = availability ?? AudioFormatAvailability.instance;
    final cached = known.resolved[url];
    if (cached != null) return cached;
    final declared = extensionOf(url);
    // Only formats ranked above the declared one are worth a probe.
    final better = candidatesFor(
      [url],
      playsOpus: playsOpus,
      availability: known,
    ).takeWhile((u) => extensionOf(u) != declared).toList();
    if (better.isEmpty) return url;
    final c = client ?? http.Client();
    try {
      for (final candidate in better) {
        final response = await c
            .send(
              http.Request('GET', candidate)..headers['Range'] = 'bytes=0-0',
            )
            .timeout(timeout);
        unawaited(response.stream.drain<void>().catchError((_) {}));
        record(candidate, response.statusCode, availability: known);
        if (response.statusCode == 200 || response.statusCode == 206) {
          return known.resolved[url] = candidate;
        }
      }
      return known.resolved[url] = url;
    } catch (error) {
      debugPrint('AudioFormatPolicy: probe for $url failed ($error)');
      return url;
    } finally {
      if (client == null) c.close();
    }
  }
}

/// What this app session has learned about which formats each server folder
/// holds. In memory only: a restart re-checks, so Opus uploaded later is
/// picked up.
class AudioFormatAvailability {
  AudioFormatAvailability();

  static final AudioFormatAvailability instance = AudioFormatAvailability();

  final Map<String, int> _misses = {};
  final Set<String> _found = {};

  /// Streamed files already resolved: declared URL -> URL to play.
  final Map<Uri, Uri> resolved = {};

  static String _key(Uri url) {
    final segments = url.pathSegments;
    final folder = segments.isEmpty
        ? ''
        : segments.take(segments.length - 1).join('/');
    return '${url.scheme}://${url.authority}/$folder|'
        '${AudioFormatPolicy.extensionOf(url)}';
  }

  void recordMissing(Uri url) {
    final key = _key(url);
    if (_found.contains(key)) return;
    _misses[key] = (_misses[key] ?? 0) + 1;
  }

  void recordFound(Uri url) {
    final key = _key(url);
    _found.add(key);
    _misses.remove(key);
  }

  bool isKnownMissing(Uri url) =>
      (_misses[_key(url)] ?? 0) >= AudioFormatPolicy.missesBeforeSkip;

  @visibleForTesting
  void clear() {
    _misses.clear();
    _found.clear();
    resolved.clear();
  }
}
