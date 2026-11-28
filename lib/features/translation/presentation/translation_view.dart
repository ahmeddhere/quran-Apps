import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/mushaf_colors.dart';
import '../../../l10n/l10n.dart';
import '../../quran/domain/ayah.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import 'translation_provider.dart';
import 'widgets/translated_ayah_tile.dart';

/// Translation Mode's body: the Mushaf from the reader's current page onward,
/// verse by verse, Arabic above its translation, as a scroll of reading cards.
///
/// It starts at the page the reader left — nothing before it is shown — and
/// runs to the end of the Mushaf. The Arabic comes from the bundled Quran
/// database (always available); each surah's translation is fetched lazily from
/// [TranslationProvider] as it scrolls into view. Not wired to audio.
class TranslationView extends StatefulWidget {
  /// The first verse shown — the opening verse of the page the reader left the
  /// Mushaf on.
  final int initialSurah;
  final int initialAyah;

  /// The first verse currently at the top of the viewport — the reader screen
  /// maps this to a page number for the app bar, the bookmark action and
  /// reading progress.
  final void Function(int surah, int ayah) onVisibleAyahChanged;

  /// Whether the very first card shows a surah header even when
  /// [initialAyah] lands mid-surah — true for the reader's own Translation
  /// Mode (entered from a Mushaf page, so the surah it opens on is always
  /// worth naming), false when a caller jumped here to one exact ayah (an
  /// ayah long-press's Tarjuma) and wants that ayah to be the very first
  /// thing on screen, unpushed by a header it didn't ask for.
  final bool showHeaderForFirstItem;

  const TranslationView({
    super.key,
    required this.initialSurah,
    required this.initialAyah,
    required this.onVisibleAyahChanged,
    this.showHeaderForFirstItem = true,
  });

  @override
  State<TranslationView> createState() => TranslationViewState();
}

class TranslationViewState extends State<TranslationView> {
  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positions = ItemPositionsListener.create();

  /// One entry per verse, from the entry position to the end of the Mushaf.
  late final List<_Slot> _slots;
  late final Map<int, int> _surahStartIndex;
  late final Map<int, Surah> _surahs;
  late final int _startSurah;
  late final int _startAyah;

  /// Arabic text per surah, loaded from the Quran DB on demand.
  final Map<int, List<Ayah>> _arabic = {};
  final Set<int> _arabicInFlight = {};

  (int, int)? _lastReportedTop;

  @override
  void initState() {
    super.initState();
    final surahs = context.read<QuranMetadataRepository>().getSurahs();
    _surahs = {for (final s in surahs) s.number: s};
    _startSurah = widget.initialSurah;
    _startAyah = widget.initialAyah;

    _slots = [];
    _surahStartIndex = {};
    for (final surah in surahs) {
      if (surah.number < _startSurah) continue;
      final from = surah.number == _startSurah ? _startAyah : 1;
      _surahStartIndex[surah.number] = _slots.length;
      for (var ayah = from; ayah <= surah.ayahCount; ayah++) {
        _slots.add(_Slot(surah.number, ayah));
      }
    }

    _positions.itemPositions.addListener(_onPositionsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TranslationProvider>().loadEditions();
      _syncVisibleSuras();
    });
  }

  @override
  void dispose() {
    _positions.itemPositions.removeListener(_onPositionsChanged);
    super.dispose();
  }

  int _indexOf(int surah, int ayah) {
    final base = _surahStartIndex[surah];
    if (base == null) return 0;
    final firstAyah = surah == _startSurah ? _startAyah : 1;
    return base + (ayah - firstAyah).clamp(0, 1 << 20);
  }

  /// Bring [surah]/[ayah] into view — jumps for a re-sync, glides otherwise.
  /// Public so the reader can re-align the list after a rotation.
  void scrollToAyah(int surah, int ayah, {required bool animate}) {
    if (!_scrollController.isAttached) return;
    final index = _indexOf(surah, ayah).clamp(0, _slots.length - 1);
    if (animate) {
      _scrollController.scrollTo(
        index: index,
        duration: AppMotion.slow,
        curve: AppMotion.enter,
        alignment: 0.06,
      );
    } else {
      _scrollController.jumpTo(index: index, alignment: 0.06);
    }
  }

  void _onPositionsChanged() {
    final positions = _positions.itemPositions.value;
    if (positions.isEmpty) return;

    final visible =
        positions
            .where((p) => p.itemTrailingEdge > 0.05 && p.itemLeadingEdge < 1)
            .toList()
          ..sort((a, b) => a.index.compareTo(b.index));
    if (visible.isEmpty) return;
    final slot = _slots[visible.first.index];
    if (_lastReportedTop != (slot.surah, slot.ayah)) {
      _lastReportedTop = (slot.surah, slot.ayah);
      widget.onVisibleAyahChanged(slot.surah, slot.ayah);
    }
    _syncVisibleSuras();
  }

  void _syncVisibleSuras() {
    final positions = _positions.itemPositions.value;
    if (positions.isEmpty) return;
    final indices = positions.map((p) => p.index);
    final first = indices.reduce((a, b) => a < b ? a : b);
    final last = indices.reduce((a, b) => a > b ? a : b);
    final surahs = <int>{
      for (var i = first; i <= last && i < _slots.length; i++) _slots[i].surah,
    };
    if (last + 1 < _slots.length) surahs.add(_slots[last + 1].surah);

    final provider = context.read<TranslationProvider>();
    for (final surah in surahs) {
      provider.ensureSuraLoaded(surah);
      _ensureArabicLoaded(surah);
    }
  }

  Future<void> _ensureArabicLoaded(int surah) async {
    if (_arabic.containsKey(surah) || _arabicInFlight.contains(surah)) return;
    _arabicInFlight.add(surah);
    final ayahs = await context.read<QuranMetadataRepository>().getSurahAyahs(
      surah,
    );
    _arabicInFlight.remove(surah);
    if (!mounted) return;
    setState(() => _arabic[surah] = ayahs);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TranslationProvider>();
    final mushaf = MushafColors.of(context);
    final selectedKeys = provider.selectedKeys;
    final noEdition = selectedKeys.isEmpty && !provider.editionsLoading;

    return ColoredBox(
      color: mushaf.pageBackground,
      child: Column(
        children: [
          if (noEdition && provider.editionsError != null)
            _Banner(text: context.l10n.translationServiceUnreachable),
          Expanded(
            child: ScrollablePositionedList.builder(
              itemScrollController: _scrollController,
              itemPositionsListener: _positions,
              initialAlignment: 0.01,
              padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
              itemCount: _slots.length,
              itemBuilder: (context, index) {
                final slot = _slots[index];
                final arabicList = _arabic[slot.surah];
                final arabicText =
                    arabicList != null && slot.ayah <= arabicList.length
                    ? arabicList[slot.ayah - 1].text
                    : '';

                // One block per selected edition; none selected leaves the
                // Arabic alone (the banner above says why when the list
                // itself never arrived).
                final entries = <TranslationEntry>[];
                for (final key in selectedKeys) {
                  final edition = provider.editionFor(key);
                  final translations = provider.suraTranslationsFor(
                    key,
                    slot.surah,
                  );
                  final translated =
                      translations != null && slot.ayah <= translations.length
                      ? translations[slot.ayah - 1]
                      : null;
                  final TranslationRowStatus status;
                  if (translations != null) {
                    status = TranslationRowStatus.ready;
                  } else if (provider.suraFailedFor(key, slot.surah)) {
                    status = TranslationRowStatus.failed;
                  } else {
                    status = TranslationRowStatus.loading;
                  }
                  // Skip an ayah the tafsir has no separate entry for.
                  if (status == TranslationRowStatus.ready &&
                      (translated?.translation.trim().isEmpty ?? true)) {
                    continue;
                  }
                  final subtitle = edition?.subtitle;
                  entries.add(
                    TranslationEntry(
                      label: selectedKeys.length > 1 && edition != null
                          ? (subtitle ?? edition.name)
                          : null,
                      labelRtl:
                          subtitle != null && (edition?.isRtl ?? false),
                      status: status,
                      text: translated?.translation,
                      footnotes: translated?.footnotes,
                      isRtl: edition?.isRtl ?? false,
                      onRetry: status == TranslationRowStatus.failed
                          ? () => provider.ensureSuraLoaded(
                              slot.surah,
                              retry: true,
                            )
                          : null,
                    ),
                  );
                }

                // A header opens every surah, and also the very first card
                // even when it lands mid-surah — unless the caller asked to
                // start on one exact ayah instead (see
                // [showHeaderForFirstItem]).
                final showHeader =
                    slot.ayah == 1 ||
                    (index == 0 && widget.showHeaderForFirstItem);

                return TranslatedAyahTile(
                  surah: slot.surah,
                  ayah: slot.ayah,
                  arabic: arabicText,
                  entries: entries,
                  surahHeader: showHeader ? _surahs[slot.surah] : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Slot {
  final int surah;
  final int ayah;

  const _Slot(this.surah, this.ayah);
}

class _Banner extends StatelessWidget {
  final String text;

  const _Banner({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: AppRadius.small,
      ),
      child: Row(
        children: [
          Icon(
            FlutterRemix.cloud_off_line,
            size: AppIconSize.small,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
