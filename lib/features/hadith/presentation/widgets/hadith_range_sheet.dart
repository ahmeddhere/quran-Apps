import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/domain/playback_speed.dart';
import '../../../audio/presentation/widgets/ayah_range_sheet.dart';
import '../../data/hadith_audio_controller.dart';
import '../../domain/hadith.dart';

/// What the sheet hands back. [range] — the From and To indices into the
/// reader's list — is null for Reset.
class HadithRangeChoice {
  const HadithRangeChoice({
    this.range,
    this.setRepeat = 1,
    this.eachRepeat = 1,
    this.speed = 1.0,
    this.onlyRange = true,
  });

  final (int, int)? range;
  final int setRepeat;
  final int eachRepeat;
  final double speed;
  final bool onlyRange;
}

/// The Hadith player's range picker — the Mushaf player's [AyahRangeSheet]
/// with hadiths for ayahs, built from its own tiles, wheel and pills: a From
/// and a To tile with one wheel editing whichever is selected, how many times
/// to play the set and each hadith, the speed, and whether to stop at To.
///
/// Pops with a [HadithRangeChoice] on Play (`range` null on Reset).
/// Dismissing the sheet changes nothing.
class HadithRangeSheet extends StatefulWidget {
  const HadithRangeSheet({
    super.key,
    required this.hadiths,
    required this.initialFirst,
    this.initialLast,
    this.setRepeat = 1,
    this.eachRepeat = 1,
    this.speed = 1.0,
    this.onlyRange = true,
  });

  /// The reader's hadiths, the ones the wheel offers.
  final List<Hadith> hadiths;
  final int initialFirst;
  final int? initialLast;
  final int setRepeat;
  final int eachRepeat;
  final double speed;
  final bool onlyRange;

  /// Null when dismissed without choosing.
  static Future<HadithRangeChoice?> show(
    BuildContext context, {
    required List<Hadith> hadiths,
    required int first,
    int? last,
    int setRepeat = 1,
    int eachRepeat = 1,
    double speed = 1.0,
    bool onlyRange = true,
  }) {
    return showModalBottomSheet<HadithRangeChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) => HadithRangeSheet(
        hadiths: hadiths,
        initialFirst: first,
        initialLast: last,
        setRepeat: setRepeat,
        eachRepeat: eachRepeat,
        speed: speed,
        onlyRange: onlyRange,
      ),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
  }

  @override
  State<HadithRangeSheet> createState() => _HadithRangeSheetState();
}

class _HadithRangeSheetState extends State<HadithRangeSheet> {
  static const _infinite = HadithAudioController.infiniteRepeat;
  static const _repeats = [_infinite, 1, 2, 3, 5];
  static String _repeatText(int v) => v == _infinite ? '∞' : '$v';

  late int _from = widget.initialFirst;
  late int _to = widget.initialLast ?? widget.initialFirst;
  bool _editingTo = false;
  late int _setRepeat = widget.setRepeat;
  late int _eachRepeat = widget.eachRepeat;
  late double _speed = widget.speed;
  late bool _onlyRange = widget.onlyRange;

  String _label(AppLocalizations l10n, int index) {
    // Every number of a joined entry ("3993، 3994"), as the reader shows it.
    final number = widget.hadiths[index].numberLabel(
      separator: l10n.localeName == 'ar' ? '، ' : ', ',
    );
    return number == null ? '${index + 1}' : l10n.hadithAudioNumber(number);
  }

  /// Edits the selected end; the other end follows if the two would cross.
  void _set(int index) => setState(() {
    if (_editingTo) {
      _to = index;
      if (_to < _from) _from = _to;
    } else {
      _from = index;
      if (_to < _from) _to = _from;
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = widget.hadiths.length;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: RangeEndTile(
                          key: const Key('hadith-range-from'),
                          label: l10n.audioRangeFrom,
                          value: _label(l10n, _from),
                          selected: !_editingTo,
                          onTap: () => setState(() => _editingTo = false),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: RangeEndTile(
                          key: const Key('hadith-range-to'),
                          label: l10n.audioRangeTo,
                          value: _label(l10n, _to),
                          selected: _editingTo,
                          onTap: () => setState(() => _editingTo = true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 96,
                    child: RangeWheel(
                      key: ValueKey('hadith-wheel-$_editingTo'),
                      initialIndex: _editingTo ? _to : _from,
                      count: count,
                      label: (i) => _label(l10n, i),
                      onChanged: _set,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: RangeCyclePill<int>(
                          label: l10n.audioRangeSetRepeat,
                          values: _repeats,
                          value: _setRepeat,
                          text: _repeatText,
                          onChanged: (v) => setState(() => _setRepeat = v),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: RangeCyclePill<int>(
                          label: l10n.hadithAudioRangeEachRepeat,
                          values: _repeats,
                          value: _eachRepeat,
                          text: _repeatText,
                          onChanged: (v) => setState(() => _eachRepeat = v),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: RangeCyclePill<double>(
                          label: l10n.audioRangeSpeed,
                          values: supportedPlaybackSpeeds,
                          value: _speed,
                          text: (v) => '$v×',
                          onChanged: (v) => setState(() => _speed = v),
                        ),
                      ),
                    ],
                  ),
                  CheckboxListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _onlyRange,
                    onChanged: (v) => setState(() => _onlyRange = v ?? true),
                    title: Text(l10n.hadithAudioRangeOnly),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.sm,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  key: const Key('hadith-range-play'),
                  onPressed: () => Navigator.of(context).pop(
                    HadithRangeChoice(
                      range: (_from, _to),
                      setRepeat: _setRepeat,
                      eachRepeat: _eachRepeat,
                      speed: _speed,
                      onlyRange: _onlyRange,
                    ),
                  ),
                  child: Text(l10n.audioRangeApply),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(
                    HadithRangeChoice(eachRepeat: _eachRepeat, speed: _speed),
                  ),
                  child: Text(l10n.commonReset),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
