import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../audio/data/audio_download_controller.dart';
import '../../audio/domain/audio_download_cancelled_exception.dart';
import '../../audio/presentation/audio_download_error_message.dart';
import '../data/subac_controller.dart';
import '../domain/subac_range_resolver.dart';

/// Downloads every ayah of [bounds] before a Subac session starts. Progress
/// shows in the reader's Subac pill ([SubacController.isPreparing]), which
/// also offers Cancel. Resolves true only once the whole range is on disk;
/// false if the reader cancelled or it failed (a failure also shows why).
Future<bool> downloadSubacRange(
  BuildContext context,
  SubacController subac,
  SubacRangeBounds bounds,
) async {
  final downloads = context.read<AudioDownloadController>();
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;

  subac.isPreparing = true;
  try {
    await downloads.ensureRangeDownloaded(
      startSurah: bounds.start.surah,
      startAyah: bounds.start.ayah,
      endSurah: bounds.end.surah,
      endAyah: bounds.end.ayah,
    );
    return true;
  } on AudioDownloadCancelledException {
    return false;
  } catch (error) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(audioDownloadErrorMessage(l10n, error))),
      );
    return false;
  } finally {
    subac.isPreparing = false;
  }
}
