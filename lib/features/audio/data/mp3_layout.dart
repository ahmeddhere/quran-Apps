import 'dart:typed_data';

/// Where a constant-bitrate MP3's audio starts, and how many bytes one
/// millisecond of it takes — what lets a gapless reciter's surah file (up to
/// ~124 MB for Al-Baqarah) be fetched one ayah at a time by HTTP range
/// instead of whole.
///
/// Read from the first few KB of the file: past an ID3v2 tag, the first
/// MPEG-1 Layer III frame gives the bitrate, and a LAME "Info" frame there
/// (a CBR file's header, holding no audio) is stepped over. A "Xing" frame
/// marks a variable-bitrate file, whose bytes do not map to time, so [parse]
/// refuses it — the caller then fetches the whole file as before.
class Mp3Layout {
  /// The byte offset of the first audio frame.
  final int audioStart;

  /// Bytes per millisecond of audio (16 at 128 kbps).
  final double bytesPerMs;

  const Mp3Layout({required this.audioStart, required this.bytesPerMs});

  /// How many bytes [parse] wants to see: enough for a large ID3 tag (cover
  /// art aside) and the frame after it.
  static const int headBytes = 64 * 1024;

  static const List<int> _kbps = [
    0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, //
  ];
  static const List<int> _sampleRates = [44100, 48000, 32000];

  /// The layout of the MP3 whose first bytes are [head], or null when it is
  /// not a constant-bitrate MPEG-1 Layer III stream, or [head] is too short
  /// to tell.
  static Mp3Layout? parse(Uint8List head) {
    var offset = 0;
    if (head.length >= 10 &&
        head[0] == 0x49 && // I
        head[1] == 0x44 && // D
        head[2] == 0x33) {
      // ID3v2: a 10-byte header, a syncsafe size, and an optional footer.
      final size =
          (head[6] & 0x7F) << 21 |
          (head[7] & 0x7F) << 14 |
          (head[8] & 0x7F) << 7 |
          (head[9] & 0x7F);
      offset = 10 + size + ((head[5] & 0x10) != 0 ? 10 : 0);
    }
    if (offset + 4 > head.length) return null;

    final b1 = head[offset + 1];
    final b2 = head[offset + 2];
    final b3 = head[offset + 3];
    final isSync = head[offset] == 0xFF && (b1 & 0xE0) == 0xE0;
    final isMpeg1 = (b1 >> 3 & 0x3) == 3;
    final isLayer3 = (b1 >> 1 & 0x3) == 1;
    final bitrateIndex = b2 >> 4;
    final rateIndex = b2 >> 2 & 0x3;
    if (!isSync ||
        !isMpeg1 ||
        !isLayer3 ||
        bitrateIndex == 0 ||
        bitrateIndex == 15 ||
        rateIndex == 3) {
      return null;
    }
    final kbps = _kbps[bitrateIndex];
    final padding = b2 >> 1 & 0x1;
    final frameSize = 144000 * kbps ~/ _sampleRates[rateIndex] + padding;

    // The Xing/Info tag sits right after the side info: 32 bytes for
    // stereo, 17 for mono.
    final mono = (b3 >> 6) == 3;
    final tagAt = offset + 4 + (mono ? 17 : 32);
    if (tagAt + 4 <= head.length) {
      final tag = String.fromCharCodes(head, tagAt, tagAt + 4);
      if (tag == 'Xing') return null;
      if (tag == 'Info') offset += frameSize;
    }
    return Mp3Layout(audioStart: offset, bytesPerMs: kbps / 8);
  }

  /// The inclusive byte range holding audio from [startMs] to [endMs].
  ///
  /// A cut lands mid-frame at either end; a decoder skips to the next frame
  /// header, so the slice plays from at most one frame (~26 ms) later.
  (int, int) byteRange(int startMs, int endMs) => (
    audioStart + (startMs * bytesPerMs).floor(),
    audioStart + (endMs * bytesPerMs).ceil() - 1,
  );
}
