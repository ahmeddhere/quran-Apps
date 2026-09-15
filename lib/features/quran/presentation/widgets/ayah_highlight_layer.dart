import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/mushaf_colors.dart';
import '../../../audio/data/audio_download_controller.dart';
import '../../../audio/data/playback_state_repository.dart';
import '../../../audio/domain/audio_download_progress.dart';
import '../../../audio/domain/playback_state.dart';
import '../../../audio/presentation/audio_download_error_message.dart';
import '../../../audio/presentation/widgets/play_pause_button.dart';
import '../../../notes/domain/word_note.dart';
import '../../../notes/domain/word_note_repository.dart';
import '../../../notes/presentation/widgets/word_note_dialog.dart';
import '../../../notes/presentation/widgets/word_notes_layer.dart';
import '../../../subac/data/subac_controller.dart';
import '../../../subac/domain/subac_phase.dart';
import '../../../subac/presentation/widgets/subac_curtain.dart';
import '../../../tags/domain/tag_repository.dart';
import '../../../tags/presentation/widgets/tag_picker_sheet.dart';
import '../../../translation/presentation/translation_picker_sheet.dart';
import '../../data/mushaf_page_store.dart';
import '../../domain/page_layout.dart';
import '../highlight/ayah_highlight.dart';
import '../highlight/ayah_highlight_geometry.dart';
import '../highlight/mushaf_highlight_layer.dart';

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

/// Resolves the exact word on a Mushaf page the reader is touching and
/// holding, and shows the action toolbar — Play, Repeat, Tag, Note, Translate
/// — floating just above it. Those actions apply to the word's whole ayah
/// ([_selected]); the toolbar's anchor narrows to the single held word
/// ([_selectedWord]) so the pill sits precisely where the finger is. There is
/// no wash on the held word itself.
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
/// The toolbar is positioned in this same widget rather than by the reader
/// screen above it, for the same reason: this is the one place that already
/// has the selected ayah's on-screen rectangle, in local coordinates that sit
/// *inside* `MushafPageSurface`'s pan-and-zoom transform — so the toolbar
/// tracks a pinch or a drag for free, the way it would if it were painted on
/// the page itself.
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

  const AyahHighlightLayer({
    super.key,
    required this.pageNumber,
    required this.child,
    this.onSelectionChanged,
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

  SelectedAyah? _selected;

  /// The exact word box the current touch-and-hold resolved to — kept
  /// alongside [_selected] because a note is pinned to one *word*, not the
  /// whole ayah. Null when nothing is selected or the press missed every
  /// word. See [_openNoteDialog].
  WordBbox? _selectedWord;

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
      setState(() => _layout ??= rendered.layout);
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

  /// Resolves a long press into the exact word it landed on, or clears the
  /// current selection when it landed on blank page. [pageFraction] is 0..1
  /// across the page in each direction — the unit
  /// [MushafPageSurface.onLongPressAt] already reports in, ready to scale
  /// straight into the layout's own pixel space.
  ///
  /// The action toolbar tracks [_selectedWord] — the single box under the
  /// finger — so the pill sits exactly where the reader is holding, not over
  /// the middle of the whole ayah. The ayah is still what Tag, Translate and
  /// Play act on: that is [_selected].
  void handleLongPressAt(Offset pageFraction) {
    final layout = _layout ??= context.read<MushafPageStore>().layoutOf(
      widget.pageNumber,
    );
    if (layout == null) return;

    final hit = _wordAt(layout, pageFraction);
    final next = hit == null
        ? null
        : SelectedAyah(surahId: hit.suraNumber, ayahNumber: hit.ayahNumber);
    // Rebuild on a move to a *different word* too, not only a different ayah —
    // otherwise the wash and toolbar would stay stuck on the first word held
    // while the finger slides along the same verse.
    if (next == _selected && _sameWord(hit, _selectedWord)) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selected = next;
      _selectedWord = hit;
    });
    widget.onSelectionChanged?.call(_selected != null);
  }

  /// Whether [a] and [b] address the same word — the triple that identifies a
  /// word on a page. Two nulls count as the same (nothing held either way).
  static bool _sameWord(WordBbox? a, WordBbox? b) =>
      a?.suraNumber == b?.suraNumber &&
      a?.ayahNumber == b?.ayahNumber &&
      a?.wordPosition == b?.wordPosition;

  /// Drops the current selection — a plain tap on the page, elsewhere from
  /// the reader screen, or turning the page (which discards this whole
  /// widget along with it, so nothing further is needed there).
  void clearSelection() {
    _selectedWord = null;
    if (_selected == null) return;
    setState(() => _selected = null);
    widget.onSelectionChanged?.call(false);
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

  // ---- toolbar actions ------------------------------------------------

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

  void _openTranslationPicker() {
    showTranslationPicker(context);
  }

  /// Opens the note dialog for the held word — pre-filled if that word
  /// already carries a note — and folds the result into [_notes] so the
  /// overlay updates without a page reload. Clearing the text (or the
  /// dialog's Delete) removes the note.
  Future<void> _openNoteDialog(WordBbox word) async {
    final surah = word.suraNumber;
    final ayah = word.ayahNumber;
    final wordIndex = word.wordPosition;

    WordNote? noteFor(WordNote n) =>
        n.surahNumber == surah &&
            n.ayahNumber == ayah &&
            n.wordIndex == wordIndex
        ? n
        : null;
    final existing = _notes
        .map(noteFor)
        .firstWhere((n) => n != null, orElse: () => null);

    final result = await WordNoteDialog.show(
      context,
      existingText: existing?.text,
    );
    if (result == null || !mounted) return;

    final repo = context.read<WordNoteRepository>();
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't save this note. Try again.")),
      );
    }
  }

  /// What the toolbar's Repeat button calls: sets [count] as how many times
  /// every ayah repeats before playback moves on — see
  /// `PlaybackStateRepository.setAyahRepeatCount`. Only that — never starts
  /// or restarts playback itself, so tapping Repeat is never mistaken for
  /// tapping Play, which owns that action on its own icon.
  void _selectAyahRepeatCount(int count) {
    HapticFeedback.selectionClick();
    context.read<PlaybackStateRepository>().setAyahRepeatCount(count);
  }

  /// What the toolbar's own [PlayPauseButton] calls — the exact same
  /// control [ReaderReciterBar]'s Play/Pause button is, just scoped to this
  /// one ayah: pauses it if it is the one already sounding, resumes it if
  /// it is the one paused, otherwise downloads only [ayah] itself (nothing
  /// further — see [AudioDownloadController]) and jumps straight to it.
  Future<void> _togglePlayPauseForAyah(SelectedAyah ayah) async {
    unawaited(HapticFeedback.lightImpact());
    try {
      await context.read<AudioDownloadController>().togglePlayPauseForAyah(
        ayah.surahId,
        ayah.ayahNumber,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(audioDownloadErrorMessage(error))));
    }
  }

  /// The ayah EveryAyah playback is currently sounding, if it is on this
  /// page — null unless playback is actually [PlaybackState.playing], even
  /// though `AudioPlaybackService` keeps reporting the last ayah it played
  /// once paused or stopped: nothing is actually being recited for this
  /// highlight to track once the session isn't audibly playing, so it
  /// disappears the instant playback pauses or stops, and returns the
  /// moment it resumes.
  ///
  /// Gapped audio makes this exact rather than inferred: the file itself
  /// *is* one ayah, so this is never anything computed from playback
  /// position — only [PlaybackStateRepository.value.currentAyah], set the
  /// moment `AudioPlaybackService` starts that ayah's file. See its own doc
  /// comment for why a leading Bismillah does not publish a currentAyah
  /// change of its own.
  SelectedAyah? _playingAyah(BuildContext context) {
    final status = context.watch<PlaybackStateRepository>().value;
    if (status.state != PlaybackState.playing) return null;
    final ayah = status.currentAyah;
    if (ayah == null) return null;
    return SelectedAyah(surahId: ayah.surah, ayahNumber: ayah.ayah);
  }

  /// One line strip per ayah on this page that sits inside [subac]'s range
  /// but whose turn has not yet come. Covers the ayah's words *and* its
  /// `wordPosition == 0` number roundel — nothing of a hidden ayah should be
  /// legible, or the reader could just read ahead. Each strip is bled a
  /// little past the tight glyph boxes (see [_bleedCurtainRect]) so stacked
  /// tashkeel and the seam between adjacent lines are covered too. Keyed by
  /// `(surah, ayah)` so [SubacCurtain] can animate each ayah's reveal
  /// independently.
  Map<(int, int), List<Rect>> _subacHiddenAyahs(
    PageLayout layout,
    SubacController subac,
  ) {
    final boxesByAyah = <(int, int), List<WordBbox>>{};
    for (final box in layout.wordBboxes) {
      if (!subac.isInRange(box.suraNumber, box.ayahNumber)) continue;
      if (subac.isRevealed(box.suraNumber, box.ayahNumber)) continue;
      (boxesByAyah[(box.suraNumber, box.ayahNumber)] ??= <WordBbox>[]).add(box);
    }
    return {
      for (final entry in boxesByAyah.entries)
        entry.key: [
          for (final line in AyahHighlightGeometry.lines(entry.value))
            _bleedCurtainRect(line),
        ],
    };
  }

  /// Grows a curtain line strip past the tight glyph box — more vertically
  /// (Arabic marks stack well above and below the letters) than horizontally
  /// — so no ink of a hidden ayah peeks out around its cover.
  static Rect _bleedCurtainRect(Rect line) {
    final vertical = line.height * 0.12;
    final horizontal = line.height * 0.04;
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

    // What the toolbar's own Play/Pause button — see [PlayPauseButton] —
    // needs: whether the *selected* ayah specifically is the one sounding,
    // and whether it is the one a foreground download is under way for. The
    // Repeat picker also reads off this same status, for how many passes are
    // currently set.
    final playbackStatus = context.watch<PlaybackStateRepository>().value;
    final activeReciterId = playbackStatus.reciter?.id;
    final downloadProgress = context.watch<AudioDownloadController>().progress;
    final isSelectedAyahDownloading =
        downloadProgress != null &&
        downloadProgress.reciterId == activeReciterId;

    // A running Subac session hides every ayah in its range whose turn has
    // not come, and marks the one it is the reader's turn to recite. Both
    // read straight off the same layout the highlights use.
    final subac = context.watch<SubacController>();
    final subacActive = subac.isActive;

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
            _notes.isNotEmpty) &&
        _layout == null) {
      _layout = context.read<MushafPageStore>().layoutOf(widget.pageNumber);
    }

    final layout = _layout;
    final selected = _selected;
    // Exactly the word under the finger — what the toolbar anchors to, so the
    // pill appears precisely where the reader is holding.
    final heldWordBoxes = layout == null || _selectedWord == null
        ? const <WordBbox>[]
        : <WordBbox>[_selectedWord!];

    final hiddenAyahs = layout == null || !subacActive
        ? const <(int, int), List<Rect>>{}
        : _subacHiddenAyahs(layout, subac);

    // The verse just recited from memory, shown only for the review moment:
    // during [SubacPhase.userReading] the ayah is still under the curtain and
    // a mark would poke out around it and give the hidden verse's place away.
    final subacReviewAyah =
        subacActive &&
            subac.phase == SubacPhase.userReview &&
            subac.currentAyah != null
        ? subac.currentAyah
        : null;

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
      if (subacReviewAyah != null)
        AyahHighlight(
          subacReviewAyah.surah,
          subacReviewAyah.ayah,
          AyahHighlightStyle.subacUser,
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
            // A reader's interlinear word notes — rendered above every wash
            // and the Subac curtain (a note is the reader's own mark, not
            // page content to be hidden) but below the action toolbar, so an
            // open selection's buttons still sit on top. Positioned entirely
            // from word coordinates: a page with no notes adds nothing here.
            if (_notes.isNotEmpty &&
                layout != null &&
                constraints.biggest.isFinite)
              WordNotesLayer(
                notes: _notes,
                layout: layout,
                renderedSize: constraints.biggest,
              ),
            if (heldWordBoxes.isNotEmpty && constraints.biggest.isFinite)
              _AyahActionToolbar.positioned(
                selectedBoxes: heldWordBoxes,
                layout: layout!,
                renderedSize: constraints.biggest,
                isPlaying: selected != null && selected == playing,
                playProgress: selected != null && isSelectedAyahDownloading
                    ? downloadProgress
                    : null,
                onPlayTap: () => _togglePlayPauseForAyah(selected!),
                ayahRepeatCount: playbackStatus.ayahRepeatCount,
                onRepeatSelected: _selectAyahRepeatCount,
                onTagTap: () => _openTagPicker(selected!),
                onTranslateTap: _openTranslationPicker,
                onNoteTap: _selectedWord == null
                    ? null
                    : () => _openNoteDialog(_selectedWord!),
              ),
          ],
        );
      },
    );
  }
}

/// The floating pill shown above (or, too close to the top, below) a selected
/// ayah: Play, Repeat, Tag, Note and Translate, in that order.
///
/// A pill with a small pointer, not a full-width bar: the reference this
/// mirrors anchors its action row directly over the selected text, and
/// [positioned] places it in exactly the same pixel space `AyahHighlightPainter`
/// paints the wash in, so the two never drift apart under a pinch or a drag.
class _AyahActionToolbar extends StatelessWidget {
  final bool pointDown;

  /// Whether the selected ayah — not just "something" — is the one actually
  /// sounding right now, and its own download progress, if any: what the
  /// toolbar's shared [PlayPauseButton] needs to render exactly the same
  /// way [ReaderReciterBar]'s own copy does.
  final bool isPlaying;
  final AudioDownloadProgress? playProgress;

  /// How many times each ayah currently repeats before playback moves on —
  /// see `PlaybackStatus.ayahRepeatCount` — shown as the checked entry in
  /// the Repeat button's own menu.
  final int ayahRepeatCount;

  final VoidCallback onPlayTap;
  final ValueChanged<int> onRepeatSelected;
  final VoidCallback onTagTap;
  final VoidCallback onTranslateTap;

  /// Opens the note dialog for the held word. Null only in the theoretical
  /// case of a selection without a resolved word, which disables the button
  /// rather than crashing.
  final VoidCallback? onNoteTap;

  const _AyahActionToolbar({
    required this.pointDown,
    required this.isPlaying,
    required this.playProgress,
    required this.ayahRepeatCount,
    required this.onPlayTap,
    required this.onRepeatSelected,
    required this.onTagTap,
    required this.onTranslateTap,
    required this.onNoteTap,
  });

  static const double _buttonSize = 40;
  static const double _buttonCount = 5;
  static const double _pillWidth = _buttonSize * _buttonCount;
  static const double _nubWidth = 14;
  static const double _nubHeight = 7;
  static const double _gap = 8;

  /// The repeat counts a tap on [_repeatButton] steps through, in order — 1
  /// through 5, then infinite, wrapping back to 1 — matching how the
  /// reference feature this mirrors orders "forever" after the finite
  /// choices rather than before them.
  static const List<int> _repeatChoices = [1, 2, 3, 4, 5];

  /// One stop past [current] in [_repeatChoices], wrapping from infinite
  /// back to the first choice the same way [current] not matching any known
  /// choice also falls back to it — a plain tap has nowhere to show "not one
  /// of these" other than just starting the cycle over.
  static int _nextRepeatCount(int current) {
    if (current == PlaybackStateRepository.infiniteAyahRepeat) {
      return _repeatChoices.first;
    }
    final index = _repeatChoices.indexOf(current);
    if (index == -1 || index == _repeatChoices.length - 1) {
      return PlaybackStateRepository.infiniteAyahRepeat;
    }
    return _repeatChoices[index + 1];
  }

  /// Wraps the toolbar in a [Positioned] placed just clear of the selected
  /// ayah's own bounding box — above it when there is room, below otherwise
  /// (a selection on the Mushaf's very first line has nowhere above it to
  /// go) — flipping the pointer to match so it always aims back at the text.
  static Widget positioned({
    required List<WordBbox> selectedBoxes,
    required PageLayout layout,
    required Size renderedSize,
    required bool isPlaying,
    required AudioDownloadProgress? playProgress,
    required int ayahRepeatCount,
    required VoidCallback onPlayTap,
    required ValueChanged<int> onRepeatSelected,
    required VoidCallback onTagTap,
    required VoidCallback onTranslateTap,
    required VoidCallback? onNoteTap,
  }) {
    final scaleX = renderedSize.width / layout.width;
    final scaleY = renderedSize.height / layout.height;

    var minX = selectedBoxes.first.minX;
    var maxX = selectedBoxes.first.maxX;
    var minY = selectedBoxes.first.minY;
    var maxY = selectedBoxes.first.maxY;
    for (final box in selectedBoxes.skip(1)) {
      minX = math.min(minX, box.minX);
      maxX = math.max(maxX, box.maxX);
      minY = math.min(minY, box.minY);
      maxY = math.max(maxY, box.maxY);
    }

    final left = minX * scaleX;
    final right = maxX * scaleX;
    final top = minY * scaleY;
    final bottom = maxY * scaleY;

    const toolbarHeight = _buttonSize + _nubHeight;
    final pointDown = top - toolbarHeight - _gap >= 0;
    final anchorY = pointDown ? top - _gap : bottom + _gap;

    final centerX = (left + right) / 2;
    final clampedLeft = (centerX - _pillWidth / 2)
        .clamp(0.0, math.max(0.0, renderedSize.width - _pillWidth))
        .toDouble();

    return Positioned(
      left: clampedLeft,
      top: pointDown ? anchorY - toolbarHeight : anchorY,
      child: _AyahActionToolbar(
        pointDown: pointDown,
        isPlaying: isPlaying,
        playProgress: playProgress,
        ayahRepeatCount: ayahRepeatCount,
        onPlayTap: onPlayTap,
        onRepeatSelected: onRepeatSelected,
        onTagTap: onTagTap,
        onTranslateTap: onTranslateTap,
        onNoteTap: onNoteTap,
      ),
    );
  }

  Widget _button({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    required Color color,
  }) {
    return SizedBox.square(
      dimension: _buttonSize,
      child: IconButton(
        padding: EdgeInsets.zero,
        iconSize: 18,
        color: color,
        icon: Icon(icon),
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }

  /// The Repeat button: a plain tap, like every other button in this
  /// toolbar, that steps to [_nextRepeatCount] — no menu to open and choose
  /// from. The current count shows as a small badge in the icon's corner
  /// (hidden at the default of 1 — nothing to call out about "don't
  /// repeat"), the only thing left to say what a bare tap just did.
  Widget _repeatButton(Color color, ColorScheme scheme) {
    final isInfinite =
        ayahRepeatCount == PlaybackStateRepository.infiniteAyahRepeat;
    final tooltip = isInfinite
        ? 'Repeat ayah (∞) — tap for 1×'
        : ayahRepeatCount > 1
        ? 'Repeat ayah ($ayahRepeatCount×) — tap for ${_nextRepeatCount(ayahRepeatCount) == PlaybackStateRepository.infiniteAyahRepeat ? '∞' : '${_nextRepeatCount(ayahRepeatCount)}×'}'
        : 'Repeat ayah — tap for 2×';
    final badgeText = isInfinite
        ? '∞'
        : ayahRepeatCount > 1
        ? '$ayahRepeatCount'
        : null;

    return SizedBox.square(
      dimension: _buttonSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          IconButton(
            padding: EdgeInsets.zero,
            iconSize: 18,
            color: color,
            icon: const Icon(FlutterRemix.repeat_line),
            tooltip: tooltip,
            onPressed: () =>
                onRepeatSelected(_nextRepeatCount(ayahRepeatCount)),
          ),
          if (badgeText != null)
            Positioned(
              right: 2,
              top: 2,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  constraints: const BoxConstraints(minWidth: 14),
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    badgeText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.4,
                      fontWeight: FontWeight.bold,
                      color: scheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onPill = scheme.onInverseSurface;

    final pill = Material(
      color: scheme.inverseSurface,
      elevation: 4,
      shape: const StadiumBorder(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlayPauseButton(
            isPlaying: isPlaying,
            progress: playProgress,
            size: _buttonSize,
            iconSize: 18,
            iconColor: onPill,
            tooltip: isPlaying ? 'Pause' : 'Play this ayah',
            onTap: onPlayTap,
          ),
          _repeatButton(onPill, scheme),
          _button(
            icon: FlutterRemix.price_tag_3_line,
            tooltip: 'Tag this ayah',
            onTap: onTagTap,
            color: onPill,
          ),
          SizedBox.square(
            dimension: _buttonSize,
            child: IconButton(
              padding: EdgeInsets.zero,
              iconSize: 18,
              color: onPill,
              icon: const Icon(FlutterRemix.file_edit_line),
              tooltip: 'Note on this word',
              onPressed: onNoteTap,
            ),
          ),
          _button(
            icon: FlutterRemix.translate,
            tooltip: 'Translation',
            onTap: onTranslateTap,
            color: onPill,
          ),
        ],
      ),
    );

    final nub = CustomPaint(
      size: const Size(_nubWidth, _nubHeight),
      painter: _NubPainter(color: scheme.inverseSurface, pointDown: pointDown),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: pointDown ? [pill, nub] : [nub, pill],
    );
  }
}

/// The small triangle under (or over) [_AyahActionToolbar]'s pill, aiming it
/// back at the text it belongs to.
class _NubPainter extends CustomPainter {
  final Color color;
  final bool pointDown;

  const _NubPainter({required this.color, required this.pointDown});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path();
    if (pointDown) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height);
    } else {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width / 2, 0);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _NubPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointDown != pointDown;
}
