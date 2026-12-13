import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/mushaf_colors.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/data/audio_download_controller.dart';
import '../../../audio/data/playback_state_repository.dart';
import '../../../audio/data/tafsir_playback_controller.dart';
import '../../../audio/domain/ayah_position.dart';
import '../../../audio/domain/playback_state.dart';
import '../../../audio/presentation/audio_download_error_message.dart';
import '../../../audio/presentation/widgets/ayah_range_sheet.dart';
import '../../../audio/presentation/widgets/reciter_picker_sheet.dart';
import '../../../audio/presentation/widgets/tafsir_reciter_picker_sheet.dart';
import '../../../hifz/data/hifz_controller.dart';
import '../../../hifz/domain/hifz_lesson.dart';
import '../../../hifz/domain/hifz_word.dart';
import '../../../hifz/presentation/widgets/hifz_range_picker.dart';
import '../../../hifz/presentation/widgets/hifz_word_marks.dart';
import '../../../notes/domain/word_note.dart';
import '../../../notes/domain/word_note_repository.dart';
import '../../../notes/presentation/widgets/word_note_dialog.dart';
import '../../../notes/presentation/widgets/word_notes_layer.dart';
import '../../../settings/data/app_settings.dart';
import '../../../settings/domain/mushaf_page_type.dart';
import '../../../subac/data/subac_controller.dart';
import '../../../subac/domain/subac_range_resolver.dart';
import '../../../subac/domain/subac_setup.dart';
import '../../../subac/domain/subac_view.dart';
import '../../../subac/group/presentation/group_subac_start_screen.dart';
import '../../../subac/group/presentation/subac_people_sheet.dart';
import '../../../subac/presentation/subac_range_download.dart';
import '../../../subac/presentation/widgets/subac_curtain.dart';
import '../../../tags/domain/tag_repository.dart';
import '../../../tags/presentation/widgets/tag_picker_sheet.dart';
import '../../../tasmee/data/tasmee_controller.dart';
import '../../../translation/presentation/ayah_translation_screen.dart';
import '../../../translation/presentation/translation_language_screen.dart';
import '../../../translation/presentation/translation_provider.dart';
import '../../data/mushaf_page_store.dart';
import '../../domain/page_layout.dart';
import '../../domain/quran_metadata_repository.dart';
import '../highlight/ayah_highlight.dart';
import '../highlight/ayah_highlight_geometry.dart';
import '../highlight/mushaf_highlight_layer.dart';
import '../quran_labels.dart';
import 'ayah_action_sheet.dart';

/// One ayah selected by touching and holding it: the surah/ayah pair
/// [AyahHighlightLayerState] resolves a press into, kept as a plain value so
/// selecting it a second time — the same word pressed again — is a
/// cheap equality check rather than a re-query.
@immutable
class SelectedAyah {
  final int surahId;
  final int ayahNumber;

  const SelectedAyah({required this.surahId, required this.ayahNumber});

  @override
  bool operator ==(Object other) =>
      other is SelectedAyah &&
      other.surahId == surahId &&
      other.ayahNumber == ayahNumber;

  @override
  int get hashCode => Object.hash(surahId, ayahNumber);
}

/// The action-sheet tiles the headphone menu also offers, run for a page
/// rather than a held ayah — see [AyahHighlightLayerState.runPageAction].
enum AyahPageAction { tafsir, tarjuma, subac, macalin, memorization }

/// Resolves the exact word on a Mushaf page the reader is touching and
/// holding, and opens the action sheet — Listen, Tag, Note — for its ayah
/// (see [showAyahActionSheet]). Those actions apply to the word's whole ayah
/// ([_selected]); the exact word held ([_selectedWord]) is only kept around
/// because Note is pinned to a word, not a whole verse. There is no wash on
/// the held word itself.
///
/// Sits directly around [child] — the page's own [QuranPageImage] — inside
/// [MushafPageSurface], which reports where a long press landed as a 0..1
/// fraction of the page through [handleLongPressAt]. That split is
/// deliberate: the surface owns the gesture (and everything it already has
/// to arbitrate that gesture against — panning, pinching, turning the leaf),
/// while this widget owns the one thing it does not need to know anything
/// about, the word coordinates that turn a point into an ayah.
///
/// Those coordinates come from the very layout the page image was rendered
/// from — the `quran-image` server returns a pixel box per word alongside each
/// page — so a highlight is measured against this page at this render width
/// rather than against a separately-measured copy of it, and cannot drift out
/// of step with what is actually on screen.
///
/// Selection is local, reachable state — not lifted into the reader screen —
/// so turning the page discards it along with this widget itself, and a
/// fresh page never has to be told to clear a selection that was never its
/// own.
class AyahHighlightLayer extends StatefulWidget {
  final int pageNumber;
  final Widget child;

  /// Fires whenever a touch-and-hold selection is made or dropped — by a
  /// long press landing on a word or on blank page, or by [clearSelection].
  ///
  /// Null by default: the paginated reader view has no use for it, since a
  /// selection there can only ever be cleared from the same page it was
  /// made on. Auto Scroll's continuous view is the one caller that needs
  /// it — see `_QuranReaderScreenState._syncAutoScrollHold` — since its
  /// pages sit inside one shared scrollable that has to know a selection
  /// exists on *some* page before it can decide whether a plain tap
  /// elsewhere should clear it or pause/resume the session instead, and
  /// whether Auto Scroll's own travel should hold off while the selection
  /// is on screen.
  final ValueChanged<bool>? onSelectionChanged;

  /// Fires the moment the action sheet's Listen button is pressed for a held
  /// ayah, before playback actually toggles — the reader screen's cue to
  /// surface [AudioMiniPlayerBar] the same way its own headphone quick
  /// action does. Null is treated as a no-op, not an error: a caller that has
  /// nowhere to show a mini player (there is none today) simply skips it.
  final VoidCallback? onAyahPlayRequested;

  /// Fires when audio [onAyahPlayRequested] announced could not start after
  /// all — Tafsiir with no timing for the ayah, or a download that failed. The
  /// reader screen's cue to put away the player it surfaced, so the reader is
  /// left with the message saying why rather than controls with nothing to
  /// play.
  final VoidCallback? onAyahPlayFailed;

  const AyahHighlightLayer({
    super.key,
    required this.pageNumber,
    required this.child,
    this.onSelectionChanged,
    this.onAyahPlayRequested,
    this.onAyahPlayFailed,
  });

  @override
  State<AyahHighlightLayer> createState() => AyahHighlightLayerState();
}

class AyahHighlightLayerState extends State<AyahHighlightLayer> {
  /// Grown around every word's tight glyph box before hit-testing, as a
  /// fraction of the page's own width. Arabic diacritics routinely sit
  /// outside the glyph they mark, and a fingertip is wider than the word it is
  /// aimed at either way, so a press just outside the ink should still land.
  ///
  /// Stated as a fraction rather than in pixels because the page is rendered
  /// at whatever width this device asks for: a fixed pixel pad would be a
  /// generous target on a small render and a stingy one on a large.
  static const double _hitPaddingFraction = 0.0137;

  /// This page's geometry, resolved the first time a press has to be answered
  /// rather than when the page is built.
  ///
  /// Laying a page out costs a few milliseconds, and every page the reader
  /// swipes past would otherwise pay it on the swipe itself. By the time a
  /// long press arrives the page has been drawn, which means its layout is
  /// already in [MushafPageStore]'s cache and this is a map lookup.
  PageLayout? _layout;

  /// The Mushaf [_layout] belongs to — its word boxes are that set's pixels,
  /// so a switch on the Page Type screen drops them and reads the new set's.
  MushafPageType? _layoutType;

  SelectedAyah? _selected;

  /// The exact word box the current touch-and-hold resolved to — kept
  /// alongside [_selected] because a note is pinned to one *word*, not the
  /// whole ayah. Null when nothing is selected or the press missed every
  /// word. See [_openNoteDialog].
  WordBbox? _selectedWord;

  /// The noted word whose note is open right now — its popup is up, or its
  /// dialog is being edited. Only this word is washed then, in place of its
  /// ayah's general wash (see [build]).
  WordBbox? _noteFocus;

  /// Every note pinned to a word on this page, loaded once when the page is
  /// built and kept in step afterward by [_openNoteDialog] — the only place a
  /// note is created, edited or removed from this widget.
  List<WordNote> _notes = const [];

  /// Whether a touch-and-hold selection is currently showing on this page —
  /// what Auto Scroll's continuous view checks before trusting its own
  /// tracking of which page a selection last landed on (see
  /// `_QuranReaderScreenState._onContinuousTapUp`), since that tracking can
  /// go stale the moment a toolbar action clears the selection out from
  /// under it.
  bool get hasSelection => _selected != null;

  /// This page's word geometry as this layer holds it — kept here after
  /// [MushafPageStore] lets its own copy go (memory pressure, its small
  /// cache). The reader falls back to it to find where the recited ayah
  /// sits, so a landscape page can still scroll to it.
  PageLayout? get layout => _layout;

  /// Every ayah on this page currently carrying at least one tag — painted as
  /// a soft, persistent wash the same way a bookmark is, but keyed off the
  /// database rather than a provider (see `TagProvider`'s own doc for why
  /// ayah-to-tag membership isn't held reactively there). Loaded once when
  /// the page is built and kept in step afterward by [_openTagPicker], the
  /// only place membership can change from this widget.
  Set<SelectedAyah> _taggedAyahs = const {};

  @override
  void initState() {
    super.initState();
    _loadTaggedAyahs();
    _loadNotes();
    _loadLayout();
  }

  /// The page geometry arrives from the server a beat after the widget first
  /// builds. [MushafPageStore.render] is the same coalesced fetch
  /// [QuranPageImage] already kicked, so this just waits on its result rather
  /// than starting a second one.
  Future<void> _loadLayout() async {
    try {
      final rendered = await context.read<MushafPageStore>().render(
        widget.pageNumber,
      );
      if (!mounted) return;
      setState(() => _layout = rendered.layout);
    } on Object {
      // A page that fails to load has no highlights to place; QuranPageImage
      // owns surfacing the failure.
    }
  }

  Future<void> _loadNotes() async {
    final rows = await context.read<WordNoteRepository>().getNotesForPage(
      widget.pageNumber,
    );
    if (!mounted) return;
    setState(() => _notes = rows);
  }

  Future<void> _loadTaggedAyahs() async {
    final rows = await context.read<TagRepository>().getTaggedAyahsForPage(
      widget.pageNumber,
    );
    if (!mounted) return;
    setState(() {
      _taggedAyahs = {
        for (final row in rows)
          SelectedAyah(surahId: row.surahId, ayahNumber: row.ayahNumber),
      };
    });
  }

  /// Whether the bottom action sheet is currently up for [_selected] —
  /// tracked so a fresh long press onto a *different* ayah while it is open
  /// pops the old sheet before opening its own, rather than stacking two.
  bool _sheetOpen = false;

  /// Bumped every time a new action sheet is opened, so an old sheet's
  /// `await` — resolved late, after [Navigator.pop] closed it to make room
  /// for a new selection — can tell it is no longer the current one and skip
  /// clearing a selection that has already moved on. See [_openActionSheet].
  int _sheetToken = 0;

  /// Resolves a long press into the exact word it landed on, opening the
  /// action sheet the moment it lands on a *different* ayah than the one
  /// already selected, or clears the current selection when it landed on
  /// blank page. [pageFraction] is 0..1 across the page in each direction —
  /// the unit [MushafPageSurface.onLongPressAt] already reports in, ready to
  /// scale straight into the layout's own pixel space.
  ///
  /// A move to a different *word* of the same ayah — the finger sliding
  /// along a verse the sheet is already open for — only updates
  /// [_selectedWord] (which Note is pinned to) without re-touching the
  /// sheet.
  void handleLongPressAt(Offset pageFraction) {
    final layout = _layout ??= context.read<MushafPageStore>().layoutOf(
      widget.pageNumber,
    );
    if (layout == null) return;

    final hit = _wordAt(layout, pageFraction);
    final next = hit == null
        ? null
        : SelectedAyah(surahId: hit.suraNumber, ayahNumber: hit.ayahNumber);
    if (next == _selected) {
      _selectedWord = hit;
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _selected = next;
      _selectedWord = hit;
    });
    widget.onSelectionChanged?.call(_selected != null);
    if (next != null) unawaited(_openActionSheet(next));
  }

  /// Opens the bottom action sheet for [ayah], closing whichever one is
  /// already up first — a drag straight from one ayah's selection onto
  /// another's skips the "landed on blank page" step in between, so nothing
  /// else would ever pop it.
  Future<void> _openActionSheet(SelectedAyah ayah) async {
    final token = ++_sheetToken;
    if (_sheetOpen) unawaited(Navigator.of(context).maybePop());
    _sheetOpen = true;
    await showAyahActionSheet(
      context,
      ayah: ayah,
      onPlayTap: () => _togglePlayPauseForAyah(ayah),
      onTafsirTap: () => _playTafsir(ayah),
      onTranslateTap: () => _openTranslationPicker(ayah),
      onTasmeeTap: () => _startTasmee(ayah),
      onSubacTap: () => _startSubacFromAyah(ayah),
      onHifzTap: () => _startHifzCheck(ayah),
      onShareTap: () => _shareAyah(ayah),
      onTagTap: () => _openTagPicker(ayah),
      onNoteTap: _selectedWord == null
          ? null
          : () => _openNoteDialog(_selectedWord!),
    );
    // A stale completion — this sheet was popped to make room for a newer
    // selection's sheet, which owns clearing things now.
    if (token != _sheetToken) return;
    _sheetOpen = false;
    if (mounted) clearSelection();
  }

  /// Drops the current selection — a plain tap on the page, elsewhere from
  /// the reader screen, the note dialog saving, or turning the page (which
  /// discards this whole widget along with it, so nothing further is needed
  /// there). Also closes the action sheet if it is the one still open for
  /// this selection.
  void clearSelection() {
    _selectedWord = null;
    if (_selected == null) return;
    setState(() => _selected = null);
    widget.onSelectionChanged?.call(false);
    if (_sheetOpen) {
      _sheetOpen = false;
      _sheetToken++;
      unawaited(Navigator.of(context).maybePop());
    }
  }

  WordBbox? _wordAt(PageLayout layout, Offset pageFraction) {
    final x = pageFraction.dx * layout.width;
    final y = pageFraction.dy * layout.height;
    final padding = layout.width * _hitPaddingFraction;
    for (final box in layout.wordBboxes) {
      if (x >= box.minX - padding &&
          x <= box.maxX + padding &&
          y >= box.minY - padding &&
          y <= box.maxY + padding) {
        return box;
      }
    }
    return null;
  }

  /// The headphone menu's way in to the action sheet's own handlers — see
  /// `_openListenMenu` in `QuranReaderScreen`. Each starts from this page's
  /// first ayah, through exactly the method the sheet's tile calls: same
  /// checks, same sheets, same session.
  void runPageAction(AyahPageAction action) {
    final page = context.read<QuranMetadataRepository>().getPage(
      widget.pageNumber,
    );
    final ayah = SelectedAyah(
      surahId: page.startSurahId,
      ayahNumber: page.startAyahNumber,
    );
    unawaited(switch (action) {
      AyahPageAction.tafsir => _playTafsir(ayah),
      AyahPageAction.tarjuma => _openTranslationPicker(ayah),
      AyahPageAction.subac => _startSubacFromAyah(ayah),
      AyahPageAction.macalin => _startHifzCheck(ayah),
      AyahPageAction.memorization => _startTasmee(ayah),
    });
  }

  // ---- toolbar actions ------------------------------------------------

  /// What the action sheet's Listen tile calls — the same single control
  /// [ReaderReciterBar]'s own Play/Pause button is, just scoped to one
  /// ayah: pauses it if it is the one already sounding, resumes it if it is
  /// the one paused, otherwise downloads only [ayah] itself (nothing
  /// further — see [AudioDownloadController]) and jumps straight to it.
  Future<void> _togglePlayPauseForAyah(SelectedAyah ayah) async {
    final downloads = context.read<AudioDownloadController>();
    // Not on the phone yet: pick the reciter first, then download only his.
    if (downloads.needsDownloadForAyah(ayah.surahId, ayah.ayahNumber)) {
      if (!await ReciterPickerSheet.pickBeforeDownload(context)) return;
      if (!mounted) return;
    }
    widget.onAyahPlayRequested?.call();
    unawaited(HapticFeedback.lightImpact());
    try {
      await downloads.togglePlayPauseForAyah(
        ayah.surahId,
        ayah.ayahNumber,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(audioDownloadErrorMessage(context.l10n, error))),
      );
    }
  }

  /// What the action sheet's Hifz tile calls: the audio player's own range
  /// sheet — From at [ayah], with its repeats, speed and "only this range" —
  /// then a teacher-led Hifz lesson over it on the Mushaf, driven from the
  /// player bar. See [HifzController].
  Future<void> _startHifzCheck(SelectedAyah ayah) async {
    // A Tasmee' session shares the mic and the speech model with Macalin.
    final tasmee = context.read<TasmeeController>();
    if (tasmee.isActive) await tasmee.stop();
    if (!mounted) return;
    await openHifzRangePicker(
      context,
      hifz: context.read<HifzController>(),
      first: AyahPosition(ayah.surahId, ayah.ayahNumber),
    );
  }

  /// What the action sheet's Tasmee' tile calls: the range sheet — From at
  /// [ayah], To where the reader likes (the same ayah for just that one) —
  /// then a Tasmee' session over it on the Mushaf itself, the ayahs hidden
  /// and the reader reciting them from memory. See [TasmeeController].
  ///
  /// It shares the reader's one ear (mic and speech model), so a Subac
  /// session or Macalin lesson ends first, and the recitation playing is
  /// paused so the mic does not hear it.
  Future<void> _startTasmee(SelectedAyah ayah) async {
    final tasmee = context.read<TasmeeController>();
    final subac = context.read<SubacController>();
    final hifz = context.read<HifzController>();
    // While the reader picks the range, the model loads in the background.
    tasmee.warmUp();
    final choice = await AyahRangeSheet.show(
      context,
      first: AyahPosition(ayah.surahId, ayah.ayahNumber),
      applyLabel: context.l10n.tasmeeStart,
      rangeOnly: true,
    );
    final range = choice?.range;
    if (range == null || !mounted) return;
    if (subac.isActive) await subac.stop();
    if (hifz.isActive) await hifz.stop();
    if (!mounted) return;
    await context.read<PlaybackStateRepository>().pause();
    await tasmee.start(range.$1, range.$2);
  }

  /// What the action sheet's Subac tile calls: starts a Subac (alternating
  /// recitation) session beginning at [ayah] rather than the reader's saved
  /// start-position choice — the reader has already picked the start by
  /// holding this ayah. The range's *end* still comes from the saved range
  /// mode (page/Surah/Juz'), exactly as the bottom nav's own Memorize
  /// destination resolves it — see `_toggleSubacFromNav` in
  /// `QuranReaderScreen`, which this mirrors but for an explicit start.
  ///
  /// Ends a session already running first, the same "Memorize toggles off"
  /// rule the nav destination follows, since starting a second session over
  /// [ayah] on top of a running one would leave two clashing at once.
  ///
  /// First asks how many people (see [SubacPeopleSheet]): one is this, the
  /// reader with the reciter; more, or a code, opens a group Subac instead
  /// (see [GroupSubacStartScreen]), its range starting at this page's Juz'.
  Future<void> _startSubacFromAyah(SelectedAyah ayah) async {
    // A group Subac owns this page; a solo one would clash with it.
    if (!identical(
      context.read<SubacView>(),
      context.read<SubacController>(),
    )) {
      return;
    }
    final choice = await SubacPeopleSheet.show(context);
    if (choice == null || !mounted) return;
    if (choice is! SubacAlone) {
      final juz = context
          .read<QuranMetadataRepository>()
          .getPage(widget.pageNumber)
          .juzNumber;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => switch (choice) {
            SubacTogether(:final people) => GroupSubacStartScreen.create(
              people: people,
              juz: juz,
            ),
            _ => const GroupSubacStartScreen.join(),
          },
        ),
      );
      return;
    }
    final subac = context.read<SubacController>();
    // A Macalin lesson or a Tasmee' session shares the mic and the speech
    // model with Subac.
    final hifz = context.read<HifzController>();
    final tasmee = context.read<TasmeeController>();
    if (subac.isActive) await subac.stop();
    if (hifz.isActive) await hifz.stop();
    if (tasmee.isActive) await tasmee.stop();
    if (!mounted) return;

    final metadata = context.read<QuranMetadataRepository>();
    final settings = context.read<AppSettings>();
    final bounds = SubacRangeResolver(metadata).forAyah(
      settings.getSubacRangeMode(),
      AyahPosition(ayah.surahId, ayah.ayahNumber),
      widget.pageNumber,
    );
    if (bounds == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.readerSubacUnavailable)),
      );
      return;
    }

    final ready = await downloadSubacRange(context, subac, bounds);
    if (!ready || !mounted) return;
    await subac.start(
      SubacSetup(
        start: bounds.start,
        end: bounds.end,
        reciterStarts: settings.getSubacReciterStarts(),
      ),
    );
  }

  /// [ayah]'s own Arabic text plus a citation line — what Share reads from,
  /// so a shared ayah is never just bare text with no indication of where in
  /// the Mushaf it came from. Null only if [ayah] somehow resolves to no
  /// text at all.
  Future<String?> _citedAyahText(SelectedAyah ayah) async {
    final metadata = context.read<QuranMetadataRepository>();
    final l10n = context.l10n;
    final verse = await metadata.getAyah(ayah.surahId, ayah.ayahNumber);
    if (verse.text.isEmpty) return null;
    final surah = metadata.getSurahs().firstWhere(
      (s) => s.number == ayah.surahId,
    );
    return '${verse.text}\n\n— ${surah.displayTitle(l10n)} '
        '(${surah.number}:${ayah.ayahNumber})';
  }

  Future<void> _shareAyah(SelectedAyah ayah) async {
    final text = await _citedAyahText(ayah);
    if (text == null) return;
    unawaited(SharePlus.instance.share(ShareParams(text: text)));
  }

  /// Tarjuma's language step, gate and all, mirrors Tools -> Translation's
  /// own [_openTranslationReader]: skip straight to [ayah]'s translation once
  /// an edition is selected *and* actually downloaded, otherwise show
  /// [TranslationLanguageScreen] — the very screen Tools uses — first. A
  /// language can still be changed later from within that screen.
  Future<void> _openTranslationPicker(SelectedAyah ayah) async {
    final provider = context.read<TranslationProvider>();
    await provider.loadEditions();
    if (!mounted) return;
    await provider.refreshDownloadStatuses();
    if (!mounted) return;
    if (!provider.selectedKeys.any(provider.isDownloaded)) {
      await TranslationLanguageScreen.show(context);
      if (!mounted) return;
      await provider.refreshDownloadStatuses();
      if (!mounted || !provider.selectedKeys.any(provider.isDownloaded)) return;
    }
    if (!mounted) return;
    await AyahTranslationScreen.show(
      context,
      surah: ayah.surahId,
      ayahNumber: ayah.ayahNumber,
    );
  }

  /// What the action sheet's Tafsir tile calls: plays [ayah]'s tafsir and then
  /// keeps going, ayah by ayah, until the recording runs out or the listener
  /// stops it.
  ///
  /// Surfaces the mini player first, exactly as pressing Listen does, so the
  /// session has visible transport — including the Stop that ends it — rather
  /// than sound with no controls. A reciter with no timing for this ayah, or an
  /// audio file that cannot be fetched, comes back as a message on the snack
  /// bar; neither is guessed around.
  Future<void> _playTafsir(SelectedAyah ayah) async {
    final tafsir = context.read<TafsirPlaybackController?>();
    final l10n = context.l10n;
    if (tafsir == null) {
      _showTafsirMessage(l10n.tafsirNotInBuild);
      return;
    }
    // Not on the phone yet: the reader picks the Sheikh before any download,
    // so no data goes on a voice they did not mean to hear.
    if (await tafsir.needsDownloadAt(ayah.surahId, ayah.ayahNumber)) {
      if (!mounted) return;
      final chosen = await TafsirReciterPickerSheet.pickBeforeDownload(context);
      if (chosen == null || !mounted) return;
    }
    widget.onAyahPlayRequested?.call();
    unawaited(HapticFeedback.lightImpact());
    try {
      // A first play downloads the whole ~50 MB file; the mini player shows
      // that as the same ring around Play a recitation download draws.
      await tafsir.playAyah(ayah.surahId, ayah.ayahNumber);
    } on TafsirUnavailableException catch (error) {
      widget.onAyahPlayFailed?.call();
      _showTafsirMessage(
        tafsirUnavailableMessage(
          l10n,
          error,
          surah: ayah.surahId,
          ayah: ayah.ayahNumber,
        ),
      );
    }
  }

  void _showTafsirMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Opens the tag picker and, once it closes, re-reads whether [ayah] still
  /// carries any tag — checking one on, or unchecking the last one off,
  /// inside the sheet — and folds that into [_taggedAyahs] so the soft
  /// highlight appears (or clears) the moment the sheet is dismissed.
  Future<void> _openTagPicker(SelectedAyah ayah) async {
    await TagPickerSheet.show(
      context,
      surahId: ayah.surahId,
      ayahNumber: ayah.ayahNumber,
      pageNumber: widget.pageNumber,
    );
    if (!mounted) return;
    final tags = await context.read<TagRepository>().getTagsForAyah(
      ayah.surahId,
      ayah.ayahNumber,
    );
    if (!mounted) return;
    setState(() {
      if (tags.isEmpty) {
        _taggedAyahs = _taggedAyahs.difference({ayah});
      } else {
        _taggedAyahs = {..._taggedAyahs, ayah};
      }
    });
  }

  /// Opens the note dialog for the held word — pre-filled if that word
  /// already carries a note — and folds the result into [_notes] so the
  /// overlay updates without a page reload. Clearing the text (or the
  /// dialog's Delete) removes the note.
  Future<void> _openNoteDialog(WordBbox word) async {
    // While the note is open for editing, only its word is marked.
    setState(() => _noteFocus = word);
    try {
      await _editNote(word);
    } finally {
      if (mounted) setState(() => _noteFocus = null);
    }
  }

  /// The text of word [wordIndex] (1-based) of [surah]:[ayah], or null when
  /// it cannot be read — the dialog then simply shows no word.
  Future<String?> _wordText(int surah, int ayah, int wordIndex) async {
    if (wordIndex < 1) return null;
    try {
      final words = await context.read<QuranMetadataRepository>().getAyahWords(
        surah,
        ayah,
      );
      return wordIndex <= words.length ? words[wordIndex - 1] : null;
    } on Object {
      return null;
    }
  }

  Future<void> _editNote(WordBbox word) async {
    final surah = word.suraNumber;
    final ayah = word.ayahNumber;
    final wordIndex = word.wordPosition;

    WordNote? noteFor(WordNote n) =>
        n.surahNumber == surah &&
            n.ayahNumber == ayah &&
            n.wordIndex == wordIndex
        ? n
        : null;
    final repo = context.read<WordNoteRepository>();
    // The held word itself, shown in the dialog. wordPosition is 1-based in
    // the ayah's words (0 is the ayah roundel — no word).
    final wordText = _wordText(surah, ayah, wordIndex);
    var existing = _notes
        .map(noteFor)
        .firstWhere((n) => n != null, orElse: () => null);
    // The page's list may not hold it yet: [_loadNotes] still running, or the
    // note was saved under another page number (the other Mushaf layout).
    // Ask the store for the word itself, so an existing note never opens as
    // an empty field — saving that would silently overwrite it.
    if (existing == null) {
      try {
        existing = await repo.getNote(
          surahNumber: surah,
          ayahNumber: ayah,
          wordIndex: wordIndex,
        );
      } on Object {
        existing = null;
      }
      if (!mounted) return;
    }

    final heldWord = await wordText;
    if (!mounted) return;

    final result = await WordNoteDialog.show(
      context,
      existingText: existing?.text,
      word: heldWord,
    );
    if (result == null || !mounted) return;

    try {
      if (result.isDelete) {
        if (existing == null) return;
        await repo.deleteNote(
          surahNumber: surah,
          ayahNumber: ayah,
          wordIndex: wordIndex,
        );
        if (!mounted) return;
        setState(
          () => _notes = [
            for (final n in _notes)
              if (noteFor(n) == null) n,
          ],
        );
      } else {
        final saved = await repo.saveNote(
          surahNumber: surah,
          ayahNumber: ayah,
          wordIndex: wordIndex,
          pageNumber: widget.pageNumber,
          text: result.text,
        );
        if (!mounted) return;
        setState(
          () => _notes = [
            for (final n in _notes)
              if (noteFor(n) == null) n,
            saved,
          ],
        );
      }
      clearSelection();
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.noteSaveFailed)));
    }
  }

  /// The ayah EveryAyah playback is currently on, if it is on this page —
  /// shown while [PlaybackState.playing] and also while
  /// [PlaybackState.paused], so a paused reader keeps its place marked on the
  /// page. Null once playback stops (or while it is still preparing).
  ///
  /// Gapped audio makes this exact rather than inferred: the file itself
  /// *is* one ayah, so this is never anything computed from playback
  /// position — only [PlaybackStateRepository.value.currentAyah], set the
  /// moment `AudioPlaybackService` starts that ayah's file. See its own doc
  /// comment for why a leading Bismillah does not publish a currentAyah
  /// change of its own.
  SelectedAyah? _playingAyah(BuildContext context) {
    final status = context.watch<PlaybackStateRepository>().value;
    final state = status.state;
    final ayah = status.currentAyah;
    if (state == PlaybackState.stopped || ayah == null) {
      _wasHighlighting = false;
      return null;
    }
    // Preparing is the hop a resume (or the move to the next ayah) passes
    // through while the clip reloads. Dropping the highlight there made it
    // vanish and flicker back; it is kept when it was already showing, and
    // simply moves when playback reaches another ayah. A fresh start from
    // stopped has nothing showing yet, so it stays blank until playing.
    if (state == PlaybackState.preparing && !_wasHighlighting) return null;
    _wasHighlighting = true;
    return SelectedAyah(surahId: ayah.surah, ayahNumber: ayah.ayah);
  }

  /// Whether the previous build painted the playing-ayah highlight — see
  /// [_playingAyah].
  bool _wasHighlighting = false;

  /// One line strip per ayah on this page that sits inside a Subac (or
  /// Tasmee') session's range but whose turn has not yet come: the page reads as clean paper where a
  /// hidden ayah is. Covers the ayah's words and the small marks round them
  /// (stop signs and the like, which are `wordPosition == 0` too) — nothing
  /// of its text may be legible, or the reader could just read ahead — but
  /// *not* its number badge: the badges stay, so the reader can see where
  /// each ayah ends. Each strip is bled a little past the tight glyph boxes
  /// (see [_bleedCurtainRect]) so stacked tashkeel and the seam between
  /// adjacent lines are covered too. Keyed by `(surah, ayah)` so
  /// [SubacCurtain] can animate each ayah's reveal independently.
  ///
  /// [isInRange], [isRevealed] and [hiddenWordsOf] are the session's own —
  /// see [SubacController] and [TasmeeController], which answer them alike.
  Map<Object, List<Rect>> _hiddenAyahs(
    PageLayout layout, {
    required bool Function(int surah, int ayah) isInRange,
    required bool Function(int surah, int ayah) isRevealed,
    required Set<int>? Function(int surah, int ayah) hiddenWordsOf,
  }) {
    // The ayahs to cover, with each one's boxes and its number badge.
    final boxes = <(int, int), List<WordBbox>>{};
    final lastWord = <(int, int), WordBbox>{};
    final marks = <(int, int), List<WordBbox>>{};
    for (final box in layout.wordBboxes) {
      if (!isInRange(box.suraNumber, box.ayahNumber)) continue;
      if (isRevealed(box.suraNumber, box.ayahNumber)) continue;
      final key = (box.suraNumber, box.ayahNumber);
      (boxes[key] ??= <WordBbox>[]).add(box);
      if (box.wordPosition <= 0) {
        (marks[key] ??= <WordBbox>[]).add(box);
      } else if (lastWord[key] == null ||
          box.wordPosition > lastWord[key]!.wordPosition) {
        lastWord[key] = box;
      }
    }
    final badge = <(int, int), WordBbox?>{
      for (final key in boxes.keys)
        key: HifzWordMarks.roundelOf(marks[key], lastWord[key]),
    };

    final lines = <Object, List<Rect>>{};
    final words = <Object, List<Rect>>{};
    for (final entry in boxes.entries) {
      final key = entry.key;
      final covered = [
        for (final box in entry.value)
          if (!identical(box, badge[key])) box,
      ];
      // The ayah being recited with AI listening: each word keeps its own
      // cover until it is said right; its marks stay covered till the end.
      final hidden = hiddenWordsOf(key.$1, key.$2);
      if (hidden != null) {
        for (final box in covered) {
          if (box.wordPosition <= 0 || hidden.contains(box.wordPosition)) {
            (words[(key.$1, key.$2, box.wordPosition)] ??= <Rect>[]).add(
              _bleedCurtainRect(_rectOf(box), word: true),
            );
          }
        }
        continue;
      }
      lines[key] = [
        for (final line in AyahHighlightGeometry.lines(covered))
          _bleedCurtainRect(line),
      ];
    }
    return {...lines, ...words};
  }

  static Rect _rectOf(WordBbox box) => Rect.fromLTRB(
    box.minX.toDouble(),
    box.minY.toDouble(),
    box.maxX.toDouble(),
    box.maxY.toDouble(),
  );

  /// Grows a curtain line strip past the tight glyph box — more vertically
  /// (Arabic marks stack well above and below the letters) than horizontally
  /// — so no ink of a hidden ayah peeks out around its cover.
  static Rect _bleedCurtainRect(Rect line, {bool word = false}) {
    // A single word's box is tighter than a line's: its marks and the gaps
    // between words need more room, or specks of a hidden word peek out.
    final vertical = line.height * (word ? 0.28 : 0.18);
    final horizontal = line.height * (word ? 0.06 : 0.07);
    return Rect.fromLTRB(
      line.left - horizontal,
      line.top - vertical,
      line.right + horizontal,
      line.bottom + vertical,
    );
  }

  @override
  Widget build(BuildContext context) {
    final playing = _playingAyah(context);

    // A running Subac session (solo or group — see [SubacView]) hides every
    // ayah in its range whose turn has not come, and marks the one being
    // recited. Both read straight off the same layout the highlights use.
    final pageType = context.select<MushafPageStore, MushafPageType>(
      (store) => store.pageType,
    );
    if (_layoutType != pageType) {
      if (_layoutType != null) {
        _layout = null;
        _selected = null;
        _selectedWord = null;
        unawaited(_loadLayout());
      }
      _layoutType = pageType;
    }

    final subac = context.watch<SubacView>();
    final subacActive = subac.isActive;

    // A Hifz lesson marks the reader's words on the page as they are heard.
    final hifz = context.watch<HifzController>();
    final hifzMarks = hifz.isActive
        ? hifz.marks
        : const <(int, int, int), HifzWordStatus>{};
    final hifzGrades = hifz.isActive
        ? hifz.grades
        : const <(int, int), HifzAyahGrade>{};

    // A Tasmee' session hides its range on the page as Subac does, the
    // current ayah lifting word by word as the reader recites it.
    final tasmee = context.watch<TasmeeController>();
    final tasmeeActive = tasmee.isActive && !subacActive;

    // Resolved as soon as the playing ayah, a tagged ayah, or a Subac
    // session needs painting, rather than waiting for a long press: unlike
    // the touch-and-hold selection, each of these has to show the moment the
    // page is on screen, with nothing for the reader to do first.
    // Synchronous and cheap once the page has been drawn — see
    // [MushafPageStore.layoutOf] — since drawing it is what laid it out.
    if ((playing != null ||
            _selected != null ||
            _taggedAyahs.isNotEmpty ||
            subacActive ||
            tasmeeActive ||
            hifzMarks.isNotEmpty ||
            hifzGrades.isNotEmpty ||
            _notes.isNotEmpty) &&
        _layout == null) {
      _layout = context.read<MushafPageStore>().layoutOf(widget.pageNumber);
    }

    final layout = _layout;
    final selected = _selected;
    final noteFocus = _noteFocus;

    final hiddenAyahs = layout == null
        ? const <Object, List<Rect>>{}
        : subacActive
        ? _hiddenAyahs(
            layout,
            isInRange: subac.isInRange,
            isRevealed: subac.isRevealed,
            hiddenWordsOf: subac.hiddenWordsOf,
          )
        : tasmeeActive
        ? _hiddenAyahs(
            layout,
            isInRange: tasmee.isInRange,
            isRevealed: tasmee.isRevealed,
            hiddenWordsOf: tasmee.hiddenWordsOf,
          )
        : const <Object, List<Rect>>{};

    // With AI listening, the reader's words: green once said right, and the
    // yellow / red tint of a word still under its cover; then the ring.
    final subacMarks = subacActive && subac.aiActive
        ? subac.marks
        : tasmeeActive
        ? tasmee.marks
        : const <(int, int, int), HifzWordStatus>{};
    final subacGrades = subacActive && subac.aiActive
        ? subac.grades
        : tasmeeActive
        ? tasmee.grades
        : const <(int, int), HifzAyahGrade>{};

    // Every wash for this page in one list for the shared
    // [MushafHighlightLayer] — declaration order here does not matter, the
    // layer restacks by [AyahHighlightStyle]. A tag is a quiet whole-verse
    // strip; the rest are word-box marks that mean "this verse, right now".
    final highlights = <AyahHighlight>[
      for (final ayah in _taggedAyahs)
        AyahHighlight(ayah.surahId, ayah.ayahNumber, AyahHighlightStyle.tag),
      if (selected != null)
        AyahHighlight(
          selected.surahId,
          selected.ayahNumber,
          AyahHighlightStyle.selection,
        ),
      if (playing != null)
        AyahHighlight(
          playing.surahId,
          playing.ayahNumber,
          AyahHighlightStyle.playing,
        ),
      // Outranks the ayah's wash above, which [MushafHighlightLayer] drops
      // for this ayah: just the one word shows while its note is open.
      if (noteFocus != null)
        AyahHighlight(
          noteFocus.suraNumber,
          noteFocus.ayahNumber,
          AyahHighlightStyle.noteFocus,
          word: noteFocus.wordPosition,
        ),
    ];

    final colors = MushafColors.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            // Every ayah wash for this page, in one shared layer — tag,
            // touch selection, the playing ayah, the Subac review verse —
            // stacked by [AyahHighlightStyle] so the quiet tag strip sits
            // under the live marks. See [MushafHighlightLayer].
            if (layout != null &&
                highlights.isNotEmpty &&
                constraints.biggest.isFinite)
              MushafHighlightLayer(
                layout: layout,
                renderedSize: constraints.biggest,
                highlights: highlights,
              ),
            // A Macalin lesson's marks — each recited word highlighted green /
            // yellow / red, and a ring round each finished ayah's number —
            // over the washes, under the curtain.
            if (layout != null &&
                (hifzMarks.isNotEmpty || hifzGrades.isNotEmpty) &&
                constraints.biggest.isFinite)
              HifzWordMarks(
                layout: layout,
                renderedSize: constraints.biggest,
                marks: hifzMarks,
                grades: hifzGrades,
              ),
            // The curtain over ayahs whose turn has not come — above the
            // washes so a hidden ayah reads as blank paper, below the
            // toolbar so a selection's actions still sit on top.
            if (hiddenAyahs.isNotEmpty && constraints.biggest.isFinite)
              SubacCurtain(
                renderedSize: constraints.biggest,
                pageWidth: layout!.width,
                pageHeight: layout.height,
                color: colors.pageBackground,
                hiddenAyahs: hiddenAyahs,
              ),
            // Over the curtain: a word still hidden shows its yellow / red
            // tint through its cover, never its text.
            if (layout != null &&
                (subacMarks.isNotEmpty || subacGrades.isNotEmpty) &&
                constraints.biggest.isFinite)
              HifzWordMarks(
                layout: layout,
                renderedSize: constraints.biggest,
                marks: subacMarks,
                grades: subacGrades,
              ),
            // A reader's word notes — a wash over each noted word, above
            // every other wash and the Subac curtain (a note is the reader's
            // own mark, not page content to be hidden). Tapping the word
            // shows its note in a popup; tapping the popup edits it. The
            // note's text is never drawn on the page. A page with no notes
            // adds nothing here.
            if (_notes.isNotEmpty &&
                layout != null &&
                constraints.biggest.isFinite)
              WordNotesLayer(
                notes: _notes,
                layout: layout,
                renderedSize: constraints.biggest,
                onEditNote: _openNoteDialog,
                onOpenWordChanged: (word) {
                  if (mounted && _noteFocus != word) {
                    setState(() => _noteFocus = word);
                  }
                },
              ),
          ],
        );
      },
    );
  }
}
