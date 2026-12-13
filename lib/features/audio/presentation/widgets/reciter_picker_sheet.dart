import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../l10n/l10n.dart';
import '../../data/audio_download_controller.dart';
import '../../data/audio_manager_controller.dart';
import '../../data/gapless_reciters.dart';
import '../../data/playback_state_repository.dart';
import '../../data/reciter_selection_controller.dart';
import '../../domain/audio_download_cancelled_exception.dart';
import '../../domain/playback_state.dart';
import '../../domain/reciter.dart';
import '../../domain/reciter_names.dart';
import '../audio_download_error_message.dart';
import 'reciter_list_items.dart';

/// The "Select a reciter" picker, opened as a bottom sheet: a search field,
/// the active reciter on its own card, then everyone else — those whose audio
/// is already on this phone first. Typing narrows it to one flat list of
/// matches, where a reciter on this phone is tagged "Saved". Opens via `showModalBottomSheet` so it inherits
/// the app's `ThemeData.bottomSheetTheme` like every other sheet.
///
/// Picking a reciter always calls [ReciterSelectionController.selectReciter]
/// to switch [PlaybackStateRepository] onto them. When this sheet was opened
/// with a [pageNumber] — the mini player's own entry point — and the newly
/// active reciter isn't already sounding, it also starts playback of that
/// page via [AudioDownloadController.playCurrentPage], downloading first if
/// this device doesn't have it yet. Opened without a [pageNumber] (the
/// reader's own reciter bar), selecting only switches the reciter and starts
/// nothing, exactly as [ReciterSelectionController.selectReciter] does on its
/// own.
class ReciterPickerSheet extends StatefulWidget {
  const ReciterPickerSheet({super.key, this.pageNumber, this.confirm = false});

  final int? pageNumber;

  /// Opened before a download ([pickBeforeDownload]): a tap only returns the
  /// reciter tapped — the current one included — and starts nothing itself.
  final bool confirm;

  /// What a Play opens when its audio is not on the phone: the reader picks
  /// the reciter first, so only the chosen one's audio is downloaded.
  /// Returns true once a reciter is picked and made active; false when the
  /// sheet was closed without a pick, in which case nothing should download.
  static Future<bool> pickBeforeDownload(BuildContext context) async {
    final selection = context.read<ReciterSelectionController>();
    final picked = await showModalBottomSheet<Reciter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const ReciterPickerSheet(confirm: true),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
    if (picked == null) return false;
    await selection.selectReciter(picked);
    return true;
  }

  static Future<void> show(BuildContext context, {int? pageNumber}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // Below the status bar, so the near-full-height sheet never runs under
      // the clock and notch.
      useSafeArea: true,
      builder: (_) => ReciterPickerSheet(pageNumber: pageNumber),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
  }

  @override
  State<ReciterPickerSheet> createState() => _ReciterPickerSheetState();
}

class _ReciterPickerSheetState extends State<ReciterPickerSheet> {
  late final AudioManagerController _manager;
  late final Future<Set<int>> _downloadedIds;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// How many times this picker has shown the "New" reciters; after
  /// [_newShowings] the tag and section go away.
  ///
  /// A batch announced from the server's audio catalog gets a key of its own,
  /// so its count starts over; the batch this build ships with keeps the
  /// first key, which phones have been counting under.
  static String get _newViewsKey {
    final ids = GaplessReciters.newIds;
    if (ids.length == GaplessReciters.bundledNewIds.length &&
        ids.containsAll(GaplessReciters.bundledNewIds)) {
      return 'reciter_picker_new_views';
    }
    return 'reciter_picker_new_views_${(ids.toList()..sort()).join('_')}';
  }
  static const int _newShowings = 3;
  bool _showNew = false;

  bool _isNew(Reciter reciter) =>
      _showNew && GaplessReciters.newIds.contains(reciter.id);

  Future<void> _countNewShowing() async {
    if (GaplessReciters.newIds.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final views = prefs.getInt(_newViewsKey) ?? 0;
      if (views >= _newShowings) return;
      await prefs.setInt(_newViewsKey, views + 1);
      if (mounted) setState(() => _showNew = true);
    } catch (_) {
      // No badge is the safe fallback.
    }
  }

  @override
  void initState() {
    super.initState();
    _manager = context.read<AudioManagerController>();
    _downloadedIds = _manager.reciterIdsWithDownloads();
    _countNewShowing();
    _search.addListener(() {
      final query = _searchKey(_search.text);
      if (query != _query) setState(() => _query = query);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _selectReciter(Reciter reciter) async {
    if (widget.confirm) {
      Navigator.of(context).pop(reciter);
      return;
    }
    final selection = context.read<ReciterSelectionController>();
    final playbackState = context.read<PlaybackStateRepository>();
    final downloadController = context.read<AudioDownloadController>();
    final pageNumber = widget.pageNumber;
    final live = playbackState.value.state != PlaybackState.stopped;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;

    Navigator.of(context).pop();

    try {
      if (live) {
        // The player stays open: the same ayah carries on in the new voice.
        await downloadController.switchReciter(
          () => selection.selectReciter(reciter, keepSessionOpen: true),
        );
        return;
      }
      await selection.selectReciter(reciter);
      if (pageNumber == null) return;
      await downloadController.playCurrentPage(pageNumber);
    } on AudioDownloadCancelledException {
      // Stop was pressed while it downloaded: nothing went wrong to report.
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(audioDownloadErrorMessage(l10n, error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final activeReciter = context
        .read<ReciterSelectionController>()
        .activeReciter;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Padding(
      // Keeps the list above the keyboard while searching.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.99,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              child: Text(
                l10n.audioSelectReciterTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            if (widget.confirm)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.xl,
                  0,
                  AppSpacing.xl,
                  AppSpacing.md,
                ),
                child: Text(
                  l10n.audioPickBeforeDownload,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.audioSearchReciters,
                  prefixIcon: const Icon(FlutterRemix.search_line),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: MaterialLocalizations.of(
                            context,
                          ).deleteButtonTooltip,
                          icon: const Icon(FlutterRemix.close_line),
                          onPressed: _search.clear,
                        ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: FutureBuilder<Set<int>>(
                future: _downloadedIds,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const LoadingView();
                  }
                  final saved = snapshot.data!;
                  final listPadding = EdgeInsets.only(
                    bottom: bottomInset + AppSpacing.sm,
                  );
                  // "Saved" is tagged only on search results: unfiltered,
                  // the "On this phone" section already says it.
                  Widget row(Reciter reciter, {bool tagSaved = false}) =>
                      ReciterRow(
                        name: reciterDisplayName(reciter.name, l10n),
                        isSelected: reciter == activeReciter,
                        isSaved: tagSaved && saved.contains(reciter.id),
                        isNew: _isNew(reciter),
                        onTap: () => _selectReciter(reciter),
                      );

                  if (_query.isNotEmpty) {
                    final matches = [
                      for (final reciter in _manager.allReciters)
                        if (reciterSearchNames(
                          reciter.name,
                        ).any((name) => _searchKey(name).contains(_query)))
                          reciter,
                    ];
                    if (matches.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(AppSpacing.xxxl),
                        child: Text(
                          l10n.commonNoResults,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    }
                    return ListView(
                      padding: listPadding,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        for (final reciter in matches)
                          row(reciter, tagSaved: true),
                      ],
                    );
                  }

                  final others = [
                    for (final reciter in _manager.allReciters)
                      if (reciter != activeReciter) reciter,
                  ];
                  final onPhone = [
                    for (final reciter in others)
                      if (saved.contains(reciter.id)) reciter,
                  ];
                  // New reciters not yet on this phone get their own section
                  // at the top, so people notice them.
                  final fresh = [
                    for (final reciter in others)
                      if (!saved.contains(reciter.id) && _isNew(reciter))
                        reciter,
                  ];
                  final rest = [
                    for (final reciter in others)
                      if (!saved.contains(reciter.id) && !_isNew(reciter))
                        reciter,
                  ];

                  return ListView(
                    padding: listPadding,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      CurrentReciterCard(
                        name: reciterDisplayName(activeReciter.name, l10n),
                        onTap: () => Navigator.of(
                          context,
                        ).pop(widget.confirm ? activeReciter : null),
                      ),
                      if (fresh.isNotEmpty) ...[
                        SectionHeader(l10n.audioNewReciters),
                        for (final reciter in fresh) row(reciter),
                      ],
                      if (onPhone.isNotEmpty) ...[
                        SectionHeader(l10n.audioOnThisPhone),
                        for (final reciter in onPhone) row(reciter),
                      ],
                      if (rest.isNotEmpty) ...[
                        SectionHeader(l10n.audioAllReciters),
                        for (final reciter in rest) row(reciter),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// [text] reduced to what a search compares: lower case, letters and digits
/// only — so "zahrani" finds "Az-Zahrani" and "abdur rashid" finds
/// "Abdur-Rashid".
String _searchKey(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
