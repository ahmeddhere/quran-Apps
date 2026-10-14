import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/directional_icons.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../audio/data/audio_download_controller.dart';
import '../../audio/domain/audio_download_cancelled_exception.dart';
import '../../audio/domain/ayah_position.dart';
import '../../audio/presentation/audio_download_error_message.dart';
import '../../quran/domain/juz.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import '../../quran/presentation/quran_reader_screen.dart';
import '../../settings/data/app_settings.dart';
import '../domain/subac_range_resolver.dart';
import '../domain/subac_setup.dart';
import 'subac_labels.dart';

/// The standalone way into a Subac (alternating recitation) session —
/// reached from the Tools screen's Subac card, never from an already-open
/// reader. Three steps in sequence, each preselected from the last choice
/// saved in Settings ("Subac Options") so a returning reader doesn't have to
/// redo the same picks every time:
///
///  1. The Ayah range to review — a "from" and "to" unit of whichever
///     granularity is chosen: page, Surah, or Juz'. The range always runs
///     from the true opening of the "from" unit to the true close of the
///     "to" unit — there is no separate "where exactly to begin" choice to
///     make, unlike the old reader-embedded toggle this replaces.
///  2. Who takes the first turn — the reciter or you.
///  3. Whether your turn is followed by a five-second review or moves
///     straight on.
///
/// Finishing downloads that range's audio (showing progress on the button)
/// and then replaces this screen with a fresh [QuranReaderScreen] already
/// running the session — so Subac never depends on wherever the reader
/// happened to be left, and closing the session (or backing out of the
/// reader) never lands back on this wizard.
class SubacSetupScreen extends StatefulWidget {
  const SubacSetupScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const SubacSetupScreen()));
  }

  @override
  State<SubacSetupScreen> createState() => _SubacSetupScreenState();
}

class _SubacSetupScreenState extends State<SubacSetupScreen> {
  static const int _stepCount = 3;

  late final AppSettings _appSettings;
  late final QuranMetadataRepository _metadata;

  int _step = 0;

  // Step 1 — range.
  late SubacRangeMode _rangeMode;
  final TextEditingController _fromPageField = TextEditingController(
    text: '${Mushaf.firstPage}',
  );
  final TextEditingController _toPageField = TextEditingController(
    text: '${Mushaf.firstPage}',
  );
  late Surah _fromSurah;
  late Surah _toSurah;
  late int _fromJuz;
  late int _toJuz;
  String? _rangeError;

  // Step 2 — who starts.
  late bool _reciterStarts;

  // Step 3 — review.
  late SubacReviewMode _reviewMode;

  bool _preparing = false;

  @override
  void initState() {
    super.initState();
    _appSettings = context.read<AppSettings>();
    _metadata = context.read<QuranMetadataRepository>();
    _rangeMode = _appSettings.getSubacRangeMode();
    _fromSurah = _metadata.getSurahs().first;
    _toSurah = _fromSurah;
    final firstJuz = _metadata.getJuzList().isEmpty
        ? 1
        : _metadata.getJuzList().first.number;
    _fromJuz = firstJuz;
    _toJuz = firstJuz;
    _reciterStarts = _appSettings.getSubacReciterStarts();
    _reviewMode = _appSettings.getSubacReviewMode();
  }

  @override
  void dispose() {
    _fromPageField.dispose();
    _toPageField.dispose();
    super.dispose();
  }

  // ---- navigation ---------------------------------------------------------

  void _back() {
    // Backing out mid-download reads as "stop this" rather than "go to the
    // previous step" — the same thing the Cancel button below does. Either
    // way [_start]'s catch clause is what actually clears [_preparing].
    if (_preparing) {
      context.read<AudioDownloadController>().cancelDownload();
      return;
    }
    if (_step == 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _step -= 1);
  }

  void _cancelPreparing() =>
      context.read<AudioDownloadController>().cancelDownload();

  Future<void> _onPrimaryPressed() async {
    if (_step == 0) {
      if (_resolveBounds() == null) return;
      setState(() {
        _rangeError = null;
        _step = 1;
      });
      return;
    }
    if (_step == 1) {
      setState(() => _step = 2);
      return;
    }
    await _start();
  }

  /// The Juz' record numbered [number], or null when it isn't in the loaded
  /// metadata.
  Juz? _juzByNumber(int number) {
    for (final juz in _metadata.getJuzList()) {
      if (juz.number == number) return juz;
    }
    return null;
  }

  /// [a] and [b] as an ordered inclusive range — swapped if picked back to
  /// front, so a "from" chosen after its "to" still resolves sensibly rather
  /// than yielding an empty session.
  SubacRangeBounds _ordered(AyahPosition a, AyahPosition b) {
    final aFirst =
        a.surah < b.surah || (a.surah == b.surah && a.ayah <= b.ayah);
    return aFirst ? (start: a, end: b) : (start: b, end: a);
  }

  /// The concrete inclusive ayah range for whichever granularity [_rangeMode]
  /// is on — always the true opening of the "from" unit through the true
  /// close of the "to" unit. Sets [_rangeError] and returns null when the
  /// current fields don't resolve to one.
  SubacRangeBounds? _resolveBounds() {
    switch (_rangeMode) {
      case SubacRangeMode.page:
        final fromPage = int.tryParse(_fromPageField.text.trim());
        final toPage = int.tryParse(_toPageField.text.trim());
        if (fromPage == null ||
            toPage == null ||
            !Mushaf.containsPage(fromPage) ||
            !Mushaf.containsPage(toPage)) {
          setState(
            () => _rangeError = context.l10n.subacEnterPageBetween(
              Mushaf.firstPage,
              Mushaf.lastPage,
            ),
          );
          return null;
        }
        final resolver = SubacRangeResolver(_metadata);
        final fromBounds = resolver.wholeCurrentPage(fromPage);
        final toBounds = resolver.wholeCurrentPage(toPage);
        if (fromBounds == null || toBounds == null) return null;
        return _ordered(fromBounds.start, toBounds.end);
      case SubacRangeMode.surah:
        return _ordered(
          AyahPosition(_fromSurah.number, 1),
          AyahPosition(_toSurah.number, _toSurah.ayahCount),
        );
      case SubacRangeMode.juz:
        final fromJuz = _juzByNumber(_fromJuz);
        final end = SubacRangeResolver(_metadata).juzEndPosition(_toJuz);
        if (fromJuz == null || end == null) return null;
        return _ordered(
          AyahPosition(fromJuz.startSurahId, fromJuz.startAyahNumber),
          end,
        );
    }
  }

  Future<void> _start() async {
    final bounds = _resolveBounds();
    if (bounds == null) {
      setState(() => _step = 0);
      return;
    }

    setState(() => _preparing = true);
    final downloads = context.read<AudioDownloadController>();
    try {
      await downloads.ensureRangeDownloaded(
        startSurah: bounds.start.surah,
        startAyah: bounds.start.ayah,
        endSurah: bounds.end.surah,
        endAyah: bounds.end.ayah,
      );
    } on AudioDownloadCancelledException {
      // The reader chose to stop — back to editing the range, no error to
      // show for a download they themselves ended.
      if (!mounted) return;
      setState(() => _preparing = false);
      return;
    } catch (error) {
      if (!mounted) return;
      setState(() => _preparing = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(audioDownloadErrorMessage(context.l10n, error)),
          ),
        );
      return;
    }
    if (!mounted) return;

    // Next time the wizard opens it starts from exactly what was just
    // chosen — the same "preselected" contract Settings' own Subac Options
    // page already promises.
    await Future.wait([
      _appSettings.setSubacRangeMode(_rangeMode),
      _appSettings.setSubacReciterStarts(value: _reciterStarts),
      _appSettings.setSubacReviewMode(_reviewMode),
    ]);
    if (!mounted) return;

    final setup = SubacSetup(
      start: bounds.start,
      end: bounds.end,
      reciterStarts: _reciterStarts,
      reviewMode: _reviewMode,
      aiListening: _appSettings.getSubacAiListening(),
    );
    final startPage = _metadata.pageForAyah(
      bounds.start.surah,
      bounds.start.ayah,
    );

    setState(() => _preparing = false);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            QuranReaderScreen(initialPage: startPage, initialSubacSetup: setup),
      ),
    );
  }

  // ---- build ----------------------------------------------------------

  static String _stepTitle(AppLocalizations l10n, int step) => switch (step) {
    0 => l10n.subacStepAyahRange,
    1 => l10n.subacStepWhoStarts,
    _ => l10n.subacStepReview,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.l10n.subacSetupTitle(_stepTitle(context.l10n, _step)),
        ),
        // Never disabled, even while [_preparing] — see [_back], which turns
        // this into "cancel the download" rather than "go to the previous
        // step" for as long as one is running, so a reader is never stuck
        // on this screen with no way off it.
        leading: IconButton(
          icon: const Icon(DirectionalIcons.back),
          onPressed: _back,
        ),
      ),
      body: SheetBody(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StepDots(step: _step, count: _stepCount),
                const SizedBox(height: AppSpacing.xl),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppMotion.duration(context, AppMotion.standard),
                    switchInCurve: AppMotion.enter,
                    switchOutCurve: AppMotion.exit,
                    child: SingleChildScrollView(
                      key: ValueKey(_step),
                      child: _buildStep(_step),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (_preparing) const _DownloadProgress(),
                if (_preparing) const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _preparing ? null : _onPrimaryPressed,
                    child: _preparing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _step == _stepCount - 1
                                ? context.l10n.subacStart
                                : context.l10n.commonNext,
                          ),
                  ),
                ),
                if (_preparing) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Center(
                    child: TextButton(
                      onPressed: _cancelPreparing,
                      child: Text(context.l10n.commonCancel),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep(int step) {
    switch (step) {
      case 0:
        return _RangeStep(
          rangeMode: _rangeMode,
          onRangeModeChanged: (mode) => setState(() {
            _rangeMode = mode!;
            _rangeError = null;
          }),
          fromPageField: _fromPageField,
          toPageField: _toPageField,
          surahs: _metadata.getSurahs(),
          fromSurah: _fromSurah,
          toSurah: _toSurah,
          onFromSurahChanged: (surah) =>
              setState(() => _fromSurah = surah ?? _fromSurah),
          onToSurahChanged: (surah) =>
              setState(() => _toSurah = surah ?? _toSurah),
          juzList: _metadata.getJuzList(),
          fromJuz: _fromJuz,
          toJuz: _toJuz,
          onFromJuzChanged: (juz) => setState(() => _fromJuz = juz ?? _fromJuz),
          onToJuzChanged: (juz) => setState(() => _toJuz = juz ?? _toJuz),
          error: _rangeError,
        );
      case 1:
        return _FirstTurnStep(
          reciterStarts: _reciterStarts,
          onChanged: (value) => setState(() => _reciterStarts = value!),
        );
      default:
        return _ReviewStep(
          reviewMode: _reviewMode,
          onChanged: (mode) => setState(() => _reviewMode = mode!),
        );
    }
  }
}

/// The wizard's own step indicator: one dot per step, the current and
/// already-passed ones filled in.
class _StepDots extends StatelessWidget {
  final int step;
  final int count;

  const _StepDots({required this.step, required this.count});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          AnimatedContainer(
            duration: AppMotion.duration(context, AppMotion.standard),
            curve: AppMotion.enter,
            width: i == step ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i <= step
                  ? scheme.primary
                  : scheme.outlineVariant.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ],
    );
  }
}

class _StepHeading extends StatelessWidget {
  final String text;

  const _StepHeading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// How far the range's audio download has gotten, while [_preparing] holds
/// the primary button disabled — so a large range (a whole Surah or Juz')
/// reads as "working" rather than "stuck", and the reader can see roughly
/// how much is left before deciding whether to wait it out or cancel.
class _DownloadProgress extends StatelessWidget {
  const _DownloadProgress();

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<AudioDownloadController>().progress;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: progress?.fraction),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          progress == null
              ? context.l10n.subacPreparingAudio
              : context.l10n.subacDownloadingAudio(
                  progress.completed,
                  progress.total,
                ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

InputDecoration _fieldDecoration(ColorScheme scheme, {String? hint}) {
  final radius = BorderRadius.circular(AppRadius.md);
  return InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: scheme.surfaceContainerHighest,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.md,
    ),
    border: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.primary, width: 2),
    ),
  );
}

/// A label above a "From"/"To" pair of fields, laid out side by side.
class _FromToRow extends StatelessWidget {
  final Widget from;
  final Widget to;

  const _FromToRow({required this.from, required this.to});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final labelStyle = theme.textTheme.labelLarge?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.subacFrom, style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              from,
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.subacTo, style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              to,
            ],
          ),
        ),
      ],
    );
  }
}

/// Step 1: the range's granularity, and its "from" and "to" unit.
class _RangeStep extends StatelessWidget {
  final SubacRangeMode rangeMode;
  final ValueChanged<SubacRangeMode?> onRangeModeChanged;

  final TextEditingController fromPageField;
  final TextEditingController toPageField;

  final List<Surah> surahs;
  final Surah fromSurah;
  final Surah toSurah;
  final ValueChanged<Surah?> onFromSurahChanged;
  final ValueChanged<Surah?> onToSurahChanged;

  final List<Juz> juzList;
  final int fromJuz;
  final int toJuz;
  final ValueChanged<int?> onFromJuzChanged;
  final ValueChanged<int?> onToJuzChanged;

  final String? error;

  const _RangeStep({
    required this.rangeMode,
    required this.onRangeModeChanged,
    required this.fromPageField,
    required this.toPageField,
    required this.surahs,
    required this.fromSurah,
    required this.toSurah,
    required this.onFromSurahChanged,
    required this.onToSurahChanged,
    required this.juzList,
    required this.fromJuz,
    required this.toJuz,
    required this.onFromJuzChanged,
    required this.onToJuzChanged,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeading(context.l10n.subacChooseRange),
        Text(
          context.l10n.subacRangeUnit,
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        RadioGroup<SubacRangeMode>(
          groupValue: rangeMode,
          onChanged: onRangeModeChanged,
          child: Column(
            children: [
              for (final mode in SubacRangeMode.values)
                RadioListTile<SubacRangeMode>(
                  contentPadding: EdgeInsets.zero,
                  title: Text(mode.label(context.l10n)),
                  value: mode,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        switch (rangeMode) {
          SubacRangeMode.page => _FromToRow(
            from: TextField(
              controller: fromPageField,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: _fieldDecoration(
                scheme,
                hint: context.l10n.commonPage,
              ),
            ),
            to: TextField(
              controller: toPageField,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: _fieldDecoration(
                scheme,
                hint: context.l10n.commonPage,
              ),
            ),
          ),
          SubacRangeMode.surah => _FromToRow(
            from: _SurahDropdown(
              surahs: surahs,
              value: fromSurah,
              onChanged: onFromSurahChanged,
            ),
            to: _SurahDropdown(
              surahs: surahs,
              value: toSurah,
              onChanged: onToSurahChanged,
            ),
          ),
          SubacRangeMode.juz => _FromToRow(
            from: _JuzDropdown(
              juzList: juzList,
              value: fromJuz,
              onChanged: onFromJuzChanged,
            ),
            to: _JuzDropdown(
              juzList: juzList,
              value: toJuz,
              onChanged: onToJuzChanged,
            ),
          ),
        },
        if (error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            error!,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
          ),
        ],
      ],
    );
  }
}

class _SurahDropdown extends StatelessWidget {
  final List<Surah> surahs;
  final Surah value;
  final ValueChanged<Surah?> onChanged;

  const _SurahDropdown({
    required this.surahs,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DropdownButtonFormField<Surah>(
      initialValue: value,
      isExpanded: true,
      menuMaxHeight: 320,
      decoration: _fieldDecoration(scheme),
      items: [
        for (final surah in surahs)
          DropdownMenuItem(
            value: surah,
            child: Text(
              '${surah.number}. ${surah.transliteration}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

class _JuzDropdown extends StatelessWidget {
  final List<Juz> juzList;
  final int value;
  final ValueChanged<int?> onChanged;

  const _JuzDropdown({
    required this.juzList,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DropdownButtonFormField<int>(
      initialValue: value,
      isExpanded: true,
      menuMaxHeight: 320,
      decoration: _fieldDecoration(scheme),
      items: [
        for (final juz in juzList)
          DropdownMenuItem(
            value: juz.number,
            child: Text(context.l10n.commonJuzPlain(juz.number)),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Step 2: who takes the first turn.
class _FirstTurnStep extends StatelessWidget {
  final bool reciterStarts;
  final ValueChanged<bool?> onChanged;

  const _FirstTurnStep({required this.reciterStarts, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeading(context.l10n.subacWhoFirst),
        RadioGroup<bool>(
          groupValue: reciterStarts,
          onChanged: onChanged,
          child: Column(
            children: [
              RadioListTile<bool>(
                title: Text(context.l10n.subacWhoReciter),
                subtitle: Text(context.l10n.subacReciterFirstSubtitle),
                value: true,
              ),
              RadioListTile<bool>(
                title: Text(context.l10n.subacWhoYou),
                subtitle: Text(context.l10n.subacYouFirstSubtitle),
                value: false,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Step 3: what happens right after the reader's own turn.
class _ReviewStep extends StatelessWidget {
  final SubacReviewMode reviewMode;
  final ValueChanged<SubacReviewMode?> onChanged;

  const _ReviewStep({required this.reviewMode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeading(context.l10n.subacAfterYourTurn),
        RadioGroup<SubacReviewMode>(
          groupValue: reviewMode,
          onChanged: onChanged,
          child: Column(
            children: [
              for (final mode in SubacReviewMode.values)
                RadioListTile<SubacReviewMode>(
                  title: Text(mode.label(context.l10n)),
                  value: mode,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
