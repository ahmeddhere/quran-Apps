import 'dart:typed_data';

/// Length of the header [fakePng] writes before its payload: the 8-byte PNG
/// signature plus a complete IHDR chunk (length, type, 13 data bytes, CRC).
const int fakePngHeaderLength = 33;

/// Bytes that carry a genuine PNG signature and IHDR chunk declaring
/// [width] × [height], followed by [payload] — enough for the page cache's
/// pairing check (`PageAssetCache.pngSize`) without encoding a real image.
/// Not decodable: for tests that never paint the page.
Uint8List fakePng(int width, int height, [List<int> payload = const []]) {
  final header = ByteData(fakePngHeaderLength)
    ..setUint32(8, 13) // IHDR data length
    ..setUint32(16, width)
    ..setUint32(20, height)
    ..setUint8(24, 8) // bit depth
    ..setUint8(25, 3); // colour type: indexed
  const signature = [137, 80, 78, 71, 13, 10, 26, 10];
  for (var i = 0; i < signature.length; i++) {
    header.setUint8(i, signature[i]);
  }
  'IHDR'.codeUnits.asMap().forEach((i, c) => header.setUint8(12 + i, c));
  return Uint8List.fromList([...header.buffer.asUint8List(), ...payload]);
}
