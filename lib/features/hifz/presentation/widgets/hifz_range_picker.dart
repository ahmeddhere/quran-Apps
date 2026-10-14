import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/l10n.dart';
import '../../../audio/data/playback_state_repository.dart';
import '../../../audio/domain/ayah_position.dart';
import '../../../audio/presentation/widgets/ayah_range_sheet.dart';
import '../../data/hifz_controller.dart';

/// The one sheet a Macalin lesson has: the audio player's own range sheet —
/// every option it has — to say what to learn, then the lesson starts.
///
/// From / To is the lesson's range, "repeat ayah" the teacher → reader pairs
/// per ayah, "repeat range" the passes through the range, speed the teacher's
/// speed, and "only play the above verses" whether it stops at To. Reset ends
/// a running lesson. [first] starts the From wheel at a held ayah.
Future<void> openHifzRangePicker(
  BuildContext context, {
  required HifzController hifz,
  AyahPosition? first,
}) async {
  final repo = context.read<PlaybackStateRepository>();
  final l10n = context.l10n;
  final current = hifz.settings;
  // While the reader picks the range, the model loads in the background.
  hifz.warmUp();
  final choice = await AyahRangeSheet.show(
    context,
    first: first ?? current?.from ?? repo.queuePosition,
    last: first != null ? null : current?.to,
    setRepeat: current?.setRepeat ?? 1,
    eachRepeat: current?.eachRepeat ?? 1,
    speed: repo.value.speed,
    applyLabel: l10n.hifzStartLesson,
    footnote: l10n.hifzAttribution,
  );
  if (choice == null) return;
  unawaited(repo.setSpeed(choice.speed));
  final range = choice.range;
  if (range == null) {
    await hifz.stop();
    return;
  }
  await hifz.start(
    HifzSettings(
      from: range.$1,
      to: range.$2,
      eachRepeat: choice.eachRepeat,
      setRepeat: choice.setRepeat,
      onlyRange: choice.onlyRange,
    ),
  );
}
