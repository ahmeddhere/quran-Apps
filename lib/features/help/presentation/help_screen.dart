import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/arabic_text.dart';
import '../../../core/widgets/accent_tile.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';

/// The app's how-to guide, opened from the reader's ⋮ menu.
///
/// Sixteen topics in four sections, in the order a new reader meets things:
/// reading the page, listening and memorising, keeping up a daily reading,
/// then the rest of the app. Each row names a feature and says in one line
/// what it is; tapping it opens the full explanation and its steps, one
/// topic at a time. A search field at the top narrows the list by any word
/// in a topic — its name, its explanation or its steps.
///
/// Read-only — nothing here changes a setting or starts anything. Every word
/// comes from the ARB files, so it follows the interface language like the
/// rest of the app.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const HelpScreen()));
  }

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final TextEditingController _search = TextEditingController();

  /// The title of the one open topic, or null when all are closed.
  String? _open;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(_HelpTopic topic) {
    setState(() => _open = _open == topic.title ? null : topic.title);
  }

  void _clearSearch() {
    _search.clear();
    setState(() {});
  }

  /// A search that leaves one topic opens it — the answer is already found
  /// — once, so the reader can still close it.
  void _onSearchChanged(String query) {
    final matches = [
      for (final section in _sections(context.l10n))
        ...section.topics.where((t) => t.matches(query.trim())),
    ];
    setState(() {
      if (query.trim().isNotEmpty && matches.length == 1) {
        _open = matches.single.title;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = _search.text.trim();
    final sections = [
      for (final section in _sections(l10n))
        (
          title: section.title,
          topics: section.topics.where((t) => t.matches(query)).toList(),
        ),
    ].where((s) => s.topics.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.commonHelp)),
      body: SheetBody(
        child: ListView(
          padding: EdgeInsets.only(
            bottom: AppSpacing.xl + MediaQuery.viewPaddingOf(context).bottom,
          ),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                0,
              ),
              child: _SearchField(
                controller: _search,
                onChanged: _onSearchChanged,
                onClear: _clearSearch,
              ),
            ),
            if (sections.isEmpty)
              _NoMatch(query: query, onClear: _clearSearch)
            else
              for (final section in sections) ...[
                SectionHeader(
                  section.title,
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.xl,
                    AppSpacing.xl,
                    AppSpacing.xl,
                    AppSpacing.sm,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: _TopicGroup(
                    topics: section.topics,
                    open: _open,
                    onToggle: _toggle,
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }

  static List<({String title, List<_HelpTopic> topics})> _sections(
    AppLocalizations l10n,
  ) => [
    (
      title: l10n.helpGroupReading,
      topics: [
        _HelpTopic(
          FlutterRemix.book_open_line,
          l10n.helpReadingTitle,
          l10n.helpReadingAbout,
          [
            l10n.helpReadingStep1,
            l10n.helpReadingStep2,
            l10n.helpReadingStep3,
            l10n.helpReadingStep4,
          ],
        ),
        _HelpTopic(
          FlutterRemix.list_unordered,
          l10n.helpFindTitle,
          l10n.helpFindAbout,
          [l10n.helpFindStep1, l10n.helpFindStep2, l10n.helpFindStep3],
        ),
        _HelpTopic(
          FlutterRemix.bookmark_line,
          l10n.helpBookmarksTitle,
          l10n.helpBookmarksAbout,
          [
            l10n.helpBookmarksStep1,
            l10n.helpBookmarksStep2,
            l10n.helpBookmarksStep3,
          ],
        ),
        _HelpTopic(
          FlutterRemix.cursor_line,
          l10n.helpAyahTitle,
          l10n.helpAyahAbout,
          [
            l10n.helpAyahStep1,
            l10n.helpAyahStep2,
            l10n.helpAyahStep3,
            l10n.helpAyahStep4,
          ],
        ),
        _HelpTopic(
          FlutterRemix.translate_2,
          l10n.helpTranslationTitle,
          l10n.helpTranslationAbout,
          [
            l10n.helpTranslationStep1,
            l10n.helpTranslationStep2,
            l10n.helpTranslationStep3,
          ],
        ),
        _HelpTopic(
          FlutterRemix.arrow_down_circle_line,
          l10n.helpAutoScrollTitle,
          l10n.helpAutoScrollAbout,
          [
            l10n.helpAutoScrollStep1,
            l10n.helpAutoScrollStep2,
            l10n.helpAutoScrollStep3,
            l10n.helpAutoScrollStep4,
          ],
        ),
      ],
    ),
    (
      title: l10n.helpGroupListening,
      topics: [
        _HelpTopic(
          FlutterRemix.headphone_line,
          l10n.helpAudioTitle,
          l10n.helpAudioAbout,
          [
            l10n.helpAudioStep1,
            l10n.helpAudioStep2,
            l10n.helpAudioStep3,
            l10n.helpAudioStep4,
          ],
        ),
        _HelpTopic(
          FlutterRemix.mic_line,
          l10n.helpSubacTitle,
          l10n.helpSubacAbout,
          [
            l10n.helpSubacStep1,
            l10n.helpSubacStep2,
            l10n.helpSubacStep3,
            l10n.helpSubacStep4,
            l10n.helpSubacStep5,
          ],
        ),
        _HelpTopic(
          FlutterRemix.user_voice_line,
          l10n.helpMacalinTitle,
          l10n.helpMacalinAbout,
          [
            l10n.helpMacalinStep1,
            l10n.helpMacalinStep2,
            l10n.helpMacalinStep3,
            l10n.helpMacalinStep4,
            l10n.helpMacalinStep5,
          ],
        ),
      ],
    ),
    (
      title: l10n.helpGroupKeepingUp,
      topics:
          [
            _HelpTopic(
              FlutterRemix.calendar_check_line,
              l10n.helpWirdTitle,
              l10n.helpWirdAbout,
              [
                l10n.helpWirdStep1,
                l10n.helpWirdStep2,
                l10n.helpWirdStep3,
                l10n.helpWirdStep4,
              ],
            ),
            _HelpTopic(
              FlutterRemix.history_line,
              l10n.helpSessionsTitle,
              l10n.helpSessionsAbout,
              [
                l10n.helpSessionsStep1,
                l10n.helpSessionsStep2,
                l10n.helpSessionsStep3,
                l10n.helpSessionsStep4,
              ],
            ),
          ],
    ),
    (
      title: l10n.helpGroupMore,
      topics: [
        _HelpTopic(
          FlutterRemix.book_line,
          l10n.helpHadithTitle,
          l10n.helpHadithAbout,
          [
            l10n.helpHadithStep1,
            l10n.helpHadithStep2,
            l10n.helpHadithStep3,
            l10n.helpHadithStep4,
          ],
        ),
        _HelpTopic(
          FlutterRemix.quill_pen_line,
          l10n.helpFiqhTitle,
          l10n.helpFiqhAbout,
          [l10n.helpFiqhStep1, l10n.helpFiqhStep2, l10n.helpFiqhStep3],
        ),
        _HelpTopic(
          FlutterRemix.apps_line,
          l10n.helpLibraryTitle,
          l10n.helpLibraryAbout,
          [l10n.helpLibraryStep1, l10n.helpLibraryStep2, l10n.helpLibraryStep3],
        ),
        _HelpTopic(
          FlutterRemix.tools_line,
          l10n.helpToolsTitle,
          l10n.helpToolsAbout,
          [
            l10n.helpToolsStep1,
            l10n.helpToolsStep2,
            l10n.helpToolsStep3,
            l10n.helpToolsStep4,
          ],
        ),
        _HelpTopic(
          FlutterRemix.settings_4_line,
          l10n.helpSettingsTitle,
          l10n.helpSettingsAbout,
          [
            l10n.helpSettingsStep1,
            l10n.helpSettingsStep2,
            l10n.helpSettingsStep3,
            l10n.helpSettingsStep4,
            l10n.helpSettingsStep5,
            l10n.helpSettingsStep6,
          ],
        ),
      ],
    ),
  ];
}

class _HelpTopic {
  final IconData icon;
  final String title;

  /// What the feature is, in a sentence or two — the row's one-line summary,
  /// then the lead paragraph once the topic is open.
  final String about;
  final List<String> steps;

  const _HelpTopic(this.icon, this.title, this.about, this.steps);

  /// Whether every word of [query] appears somewhere in this topic. Arabic
  /// is matched without its diacritics and letter variants, Latin without
  /// case.
  bool matches(String query) {
    if (query.isEmpty) return true;
    final haystack = _fold([title, about, ...steps].join(' '));
    return _fold(
      query,
    ).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).every(haystack.contains);
  }

  static String _fold(String text) => ArabicText.normalize(text.toLowerCase());
}

/// The search box at the top of the sheet: a field on the paper rather than
/// in the navy bar, so opening Help doesn't raise the keyboard before the
/// reader has looked at the list.
class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextField(
      key: const Key('help-search'),
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: l10n.helpSearchHint,
        prefixIcon: const Icon(FlutterRemix.search_line),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.commonClear,
                icon: const Icon(FlutterRemix.close_line),
                onPressed: onClear,
              ),
      ),
    );
  }
}

/// A search that matches nothing: what was searched for, and what to try.
class _NoMatch extends StatelessWidget {
  final String query;
  final VoidCallback onClear;

  const _NoMatch({required this.query, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xxxl,
        AppSpacing.xl,
        0,
      ),
      child: Column(
        children: [
          Text(
            l10n.helpNoMatch(query),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.helpNoMatchHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(onPressed: onClear, child: Text(l10n.commonClear)),
        ],
      ),
    );
  }
}

/// One section's topics on a single raised panel, a hairline between rows —
/// a grouped list, so a section reads as one thing rather than a stack of
/// separate cards.
class _TopicGroup extends StatelessWidget {
  final List<_HelpTopic> topics;
  final String? open;
  final ValueChanged<_HelpTopic> onToggle;

  const _TopicGroup({
    required this.topics,
    required this.open,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, topic) in topics.indexed) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: AppSpacing.lg + AppSizes.badge + AppSpacing.md,
              ),
            _TopicRow(
              key: ValueKey(topic.title),
              topic: topic,
              isOpen: open == topic.title,
              onTap: () => onToggle(topic),
            ),
          ],
        ],
      ),
    );
  }
}

/// A topic: its icon, name and one-line summary, opening in place onto the
/// full explanation and its steps.
class _TopicRow extends StatefulWidget {
  final _HelpTopic topic;
  final bool isOpen;
  final VoidCallback onTap;

  const _TopicRow({
    super.key,
    required this.topic,
    required this.isOpen,
    required this.onTap,
  });

  @override
  State<_TopicRow> createState() => _TopicRowState();
}

class _TopicRowState extends State<_TopicRow> {
  @override
  void didUpdateWidget(_TopicRow old) {
    super.didUpdateWidget(old);
    if (widget.isOpen && !old.isOpen) {
      // Once it has grown, bring the whole topic into view — the steps of a
      // topic near the bottom would otherwise open below the fold.
      final duration = AppMotion.duration(context, AppMotion.standard);
      Future<void>.delayed(duration, () {
        if (!mounted || !widget.isOpen) return;
        Scrollable.ensureVisible(
          context,
          duration: AppMotion.duration(context, AppMotion.standard),
          curve: AppMotion.enter,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final topic = widget.topic;
    final isOpen = widget.isOpen;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: isOpen,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AccentTile(
                    child: Icon(
                      topic.icon,
                      size: AppIconSize.listInline,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(topic.title, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        // The summary in one line while closed; open, the
                        // full text leads the body below instead.
                        AnimatedOpacity(
                          opacity: isOpen ? 0 : 1,
                          duration: AppMotion.duration(context, AppMotion.fast),
                          curve: AppMotion.enter,
                          child: Text(
                            topic.about,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: AnimatedRotation(
                      turns: isOpen ? 0.5 : 0,
                      duration: AppMotion.duration(context, AppMotion.fast),
                      curve: AppMotion.enter,
                      child: Icon(
                        FlutterRemix.arrow_down_s_line,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Height is the one thing that has to move for a panel to open in
        // place; it grows on the strong ease-out and closes faster than it
        // opened.
        AnimatedSize(
          duration: AppMotion.duration(context, AppMotion.standard),
          reverseDuration: AppMotion.duration(context, AppMotion.fast),
          curve: AppMotion.enter,
          alignment: AlignmentDirectional.topStart,
          child: isOpen
              ? _TopicBody(topic: topic)
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// An open topic: what it is, then the steps as a numbered rail — the
/// numbers are a real sequence, done in order.
class _TopicBody extends StatefulWidget {
  final _HelpTopic topic;

  const _TopicBody({required this.topic});

  @override
  State<_TopicBody> createState() => _TopicBodyState();
}

class _TopicBodyState extends State<_TopicBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal;

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Lead paragraph first, then each step 40ms after the one before (the
    // app's list stagger, capped), each fading in over [AppMotion.standard].
    final total =
        AppMotion.staggerDelay(widget.topic.steps.length) + AppMotion.standard;
    final duration = AppMotion.duration(context, total);
    if (duration == Duration.zero) {
      _reveal.value = 1;
    } else if (!_reveal.isAnimating && _reveal.value == 0) {
      _reveal.duration = duration;
      _reveal.forward();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  /// Row [index]'s share of the reveal: it starts at its stagger delay and
  /// takes [AppMotion.standard], on the strong ease-out.
  Animation<double> _slot(int index) {
    final total = _reveal.duration?.inMilliseconds ?? 0;
    if (total == 0) return const AlwaysStoppedAnimation(1);
    final start = AppMotion.staggerDelay(index).inMilliseconds / total;
    final end = (start + AppMotion.standard.inMilliseconds / total).clamp(
      0.0,
      1.0,
    );
    return CurvedAnimation(
      parent: _reveal,
      curve: Interval(start, end, curve: AppMotion.enter),
    );
  }

  Widget _rise(int index, Widget child) {
    final slot = _slot(index);
    return FadeTransition(
      opacity: slot,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.15),
          end: Offset.zero,
        ).animate(slot),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final steps = widget.topic.steps;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg + AppSizes.badge + AppSpacing.md,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rise(
            0,
            Text(
              widget.topic.about,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            header: true,
            child: Text(
              context.l10n.helpHowToUse,
              style: theme.textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (i, step) in steps.indexed)
            _rise(
              i + 1,
              _Step(number: i + 1, text: step, isLast: i == steps.length - 1),
            ),
        ],
      ),
    );
  }
}

/// One step on the rail: its number in a small circle, a line down to the
/// next step's circle, the sentence beside it.
class _Step extends StatelessWidget {
  final int number;
  final String text;
  final bool isLast;

  const _Step({required this.number, required this.text, required this.isLast});

  static const double _dot = 26;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return MergeSemantics(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: _dot,
              child: Column(
                children: [
                  Semantics(
                    label: context.l10n.helpStepNumber(number),
                    excludeSemantics: true,
                    child: Container(
                      width: _dot,
                      height: _dot,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.of(context).tint,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$number',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 1.5,
                        margin: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        color: scheme.outlineVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Padding(
                // The first line sits level with the circle's middle; the
                // gap below spaces this step from the next.
                padding: EdgeInsets.only(
                  top: 2,
                  bottom: isLast ? 0 : AppSpacing.lg,
                ),
                child: Text(text, style: theme.textTheme.bodyLarge),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
