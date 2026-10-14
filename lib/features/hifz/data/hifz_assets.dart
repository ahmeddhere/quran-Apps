import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

/// The small, bundled companions of the downloaded recognition model:
/// its mel filterbank, normalisation constants and vocabulary. Exported from
/// the model files by `tools/export_flutter_assets.py` in the quran-Asr folder.
class HifzAssets {
  static const String _dir = 'assets/hifz';

  /// 80 × 257 slaney mel filterbank, row-major.
  final Float32List filterbank;

  /// Fixed global CMVN for phone-recorded audio (`tlog_*`).
  final Float32List cmvnMean;
  final Float32List cmvnStd;

  /// SentencePiece pieces by token id.
  final List<String> vocab;

  const HifzAssets({
    required this.filterbank,
    required this.cmvnMean,
    required this.cmvnStd,
    required this.vocab,
  });

  static Future<HifzAssets>? _cached;

  static Future<HifzAssets> load([AssetBundle? bundle]) =>
      _cached ??= _load(bundle ?? rootBundle);

  static Future<HifzAssets> _load(AssetBundle bundle) async {
    final fb = await bundle.load('$_dir/mel_filterbank.f32');
    final cmvn =
        jsonDecode(await bundle.loadString('$_dir/cmvn.json'))
            as Map<String, dynamic>;
    final vocab =
        (jsonDecode(await bundle.loadString('$_dir/vocab.json'))
                as List<dynamic>)
            .cast<String>();
    return HifzAssets(
      filterbank: float32FromLittleEndian(fb),
      cmvnMean: _floats(cmvn['tlog_mean']),
      cmvnStd: _floats(cmvn['tlog_std']),
      vocab: vocab,
    );
  }

  static Float32List _floats(dynamic list) => Float32List.fromList(
    (list as List<dynamic>).map((e) => (e as num).toDouble()).toList(),
  );
}

/// Reads a little-endian float32 file without assuming the asset's byte
/// offset is 4-aligned (a direct `asFloat32List` view would require it).
Float32List float32FromLittleEndian(ByteData data) {
  final out = Float32List(data.lengthInBytes ~/ 4);
  for (var i = 0; i < out.length; i++) {
    out[i] = data.getFloat32(i * 4, Endian.little);
  }
  return out;
}
