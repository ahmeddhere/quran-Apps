import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Thrown when a timing response is not one the server sealed for this
/// request — a different key, a truncated download, or an edited body.
class TafsirTimingCipherException implements Exception {
  final String message;

  const TafsirTimingCipherException(this.message);

  @override
  String toString() => 'TafsirTimingCipherException: $message';
}

/// The app's half of the tafsir timing protocol served by the quran-image
/// server (`quran_image/tafsir_timings.py`): signs requests, and opens the
/// timing sets the server seals for each one.
///
/// Built from the app key alone. The master key the files are stored under
/// never reaches the app — the server unseals with it and re-seals for the
/// request, under a key derived from the app key and that request's nonce, so
/// a body captured off the network belongs to one request only.
///
/// The sealed format is `QTT1 | nonce(16) | ciphertext | tag(32)`: ciphertext
/// is the plaintext XORed with HMAC-SHA256(encKey, nonce ‖ block counter), and
/// the tag is HMAC-SHA256(macKey, everything before it), checked before a
/// byte is decrypted. Only HMAC-SHA256, so the Python side needs nothing
/// outside its standard library.
class TafsirTimingCipher {
  static const List<int> _magic = [0x51, 0x54, 0x54, 0x31]; // "QTT1"
  static const int _nonceLength = 16;
  static const int _tagLength = 32;

  final Hmac _appKey;
  final Hmac _auth;

  TafsirTimingCipher(List<int> appKey)
    : _appKey = Hmac(sha256, appKey),
      _auth = Hmac(sha256, _derive(Hmac(sha256, appKey), 'tafsir-timing/auth'));

  /// The `X-TT-Sig` value for a request to [endpoint] (`manifest`, or
  /// `reciters/<id>`), as the server recomputes it.
  String sign({
    required String endpoint,
    required String device,
    required String time,
    required String nonce,
  }) => _auth
      .convert(utf8.encode('$endpoint\n$device\n$time\n$nonce'))
      .toString();

  /// The plaintext of [sealed], the body the server sent in answer to the
  /// request that carried [requestNonce].
  Uint8List openResponse(Uint8List sealed, String requestNonce) {
    final key = _derive(_appKey, 'tafsir-timing/resp/$requestNonce');
    final perRequest = Hmac(sha256, key);
    return _open(
      sealed,
      Hmac(sha256, _derive(perRequest, 'enc')),
      Hmac(sha256, _derive(perRequest, 'mac')),
    );
  }

  static List<int> _derive(Hmac key, String label) =>
      key.convert(utf8.encode(label)).bytes;

  static Uint8List _open(Uint8List sealed, Hmac enc, Hmac mac) {
    const header = 4 + _nonceLength;
    if (sealed.length < header + _tagLength) {
      throw const TafsirTimingCipherException('response too short');
    }
    for (var i = 0; i < _magic.length; i++) {
      if (sealed[i] != _magic[i]) {
        throw const TafsirTimingCipherException('not a timing response');
      }
    }
    final bodyEnd = sealed.length - _tagLength;
    final expected = mac.convert(Uint8List.sublistView(sealed, 0, bodyEnd));
    if (!_constantTimeEquals(
      expected.bytes,
      Uint8List.sublistView(sealed, bodyEnd),
    )) {
      throw const TafsirTimingCipherException('signature does not match');
    }

    final nonce = Uint8List.sublistView(sealed, 4, header);
    final out = Uint8List(bodyEnd - header);
    final counterInput = Uint8List(_nonceLength + 8)..setAll(0, nonce);
    final counter = ByteData.sublistView(counterInput, _nonceLength);
    for (var block = 0; block * 32 < out.length; block++) {
      // Big-endian 64-bit counter; the high half is always 0 for files this
      // size, and two 32-bit writes keep it working where setUint64 doesn't.
      counter.setUint32(4, block);
      final pad = enc.convert(counterInput).bytes;
      final start = block * 32;
      for (var i = 0; i < 32 && start + i < out.length; i++) {
        out[start + i] = sealed[header + start + i] ^ pad[i];
      }
    }
    return out;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
