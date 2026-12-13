import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reading_typography.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../l10n/l10n.dart';
import '../../../adkar/domain/adkar.dart';
import '../../../adkar/presentation/adkar_provider.dart';
import '../../../adkar/presentation/adkar_reader_screen.dart';
import '../../../hadith/domain/hadith.dart';
import '../../../hadith/presentation/hadith_page.dart';
import '../../../hadith/presentation/hadith_provider.dart';
import '../../../hadith/presentation/isnad_parser.dart';
import '../../../quran/presentation/widgets/reader_bottom_nav.dart';

/// Thaakiratal Yowm — "Today's Reminder": one hadith or one dua, drawn
/// from what the app already bundles (every hadith book through
/// [HadithProvider.dailyHadith], and the Hisnul Muslim catalog
/// [AdkarProvider] already holds), never a list of its own.
///
/// A fresh random pick is made each time the screen is opened, and it stays
/// put while that screen is showing: each book and Hisnul Muslim are equally
/// likely, and the last [_DailyReminderCardState._recentMax] picks are
/// avoided. Only the Arabic text is shown.
///
/// Fills whatever height its parent gives it; a reminder longer than that
/// scrolls inside the card rather than pushing the page.
class DailyReminderCard extends StatefulWidget {
  /// Passed on to [HadithPage] when the hadith is opened, the same
  /// way every other route into the Hadith reader carries it.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const DailyReminderCard({super.key, required this.onSwitchDestination});

  /// Longest dua (in characters) the card prefers — the same "a quote, not
  /// a page" bound the hadith pool is held to.
  static const int _duaMaxLength = 300;

  @override
  State<DailyReminderCard> createState() => _DailyReminderCardState();
}

class _DailyReminderCardState extends State<DailyReminderCard> {
  late Future<_Reminder?> _reminder;

  /// The last picks, newest first, kept across launches so a reminder
  /// doesn't come back soon after it was shown.
  static const String _recentKey = 'daily_reminder_recent';
  static const int _recentMax = 100;

  /// How many random draws inside one source before settling for a
  /// recently shown one (only likely in a very small pool).
  static const int _drawsPerSource = 8;

  /// Stand-in for [_recentKey] when SharedPreferences can't be reached.
  static List<String> _memoryRecent = const [];

  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _reminder = _load();
  }

  /// Picks one source fairly — every hadith book and the Hisnul Muslim
  /// catalog each count once, whatever their size, so a big book (Ahmad,
  /// Bukhari) is no likelier than a small one — never the same source
  /// twice running when another exists, then one item in it not among the
  /// recent picks.
  Future<_Reminder?> _load() async {
    final hadithProvider = context.read<HadithProvider>();
    final categories = context.read<AdkarProvider>().categories;
    final recent = await _readRecent();
    final recentSet = recent.toSet();
    final lastSource = recent.isEmpty ? null : _sourceOfKey(recent.first);

    final duaCategories = [
      for (final category in categories)
        if (category.items.isNotEmpty) category,
    ];
    final sources = <String>[
      for (final book in hadithProvider.books) 'h:${book.id}',
      if (duaCategories.isNotEmpty) 'd',
    ]..shuffle(_random);
    if (sources.length > 1 && sources.first == lastSource) {
      final swap = 1 + _random.nextInt(sources.length - 1);
      final first = sources[0];
      sources[0] = sources[swap];
      sources[swap] = first;
    }

    for (final source in sources) {
      final reminder = source == 'd'
          ? _pickDua(duaCategories, recentSet)
          : await _pickHadith(
              hadithProvider,
              int.parse(source.substring(2)),
              recentSet,
            );
      if (reminder != null) {
        await _remember(reminder.key, recent);
        return reminder;
      }
    }
    return null;
  }

  Future<_Reminder?> _pickHadith(
    HadithProvider provider,
    int bookId,
    Set<String> recent,
  ) async {
    final book = provider.books.where((b) => b.id == bookId).firstOrNull;
    Hadith? hadith;
    for (var draw = 0; draw < _drawsPerSource; draw++) {
      final candidate = await provider.dailyHadith(
        _random.nextInt(0x7fffffff),
        bookId: bookId,
      );
      if (candidate == null) return null;
      hadith = candidate;
      if (!recent.contains(_hadithKey(candidate))) break;
    }
    final picked = hadith!;
    return _Reminder(
      key: _hadithKey(picked),
      isHadith: true,
      arabic: matnTextOf(picked),
      source: picked.citation,
      onOpen: book == null
          ? null
          : (context) => HadithPage.show(
              context,
              book: book,
              initialHadithId: picked.id,
              onSwitchDestination: widget.onSwitchDestination,
            ),
    );
  }

  /// A random chapter first, then a random dua in it, so one long chapter
  /// doesn't crowd the rest out. Short duas are preferred — see
  /// [DailyReminderCard._duaMaxLength].
  _Reminder? _pickDua(List<AdkarCategory> categories, Set<String> recent) {
    bool isShort(AdkarDhikr d) =>
        d.text.length <= DailyReminderCard._duaMaxLength;
    List<AdkarDhikr> poolOf(AdkarCategory category) {
      final short = category.items.where(isShort).toList();
      return short.isEmpty ? category.items : short;
    }

    final withShort = categories.where((c) => c.items.any(isShort)).toList();
    final chapters = withShort.isEmpty ? categories : withShort;

    late AdkarCategory category;
    late AdkarDhikr dhikr;
    for (var draw = 0; draw < _drawsPerSource; draw++) {
      category = chapters[_random.nextInt(chapters.length)];
      final pool = poolOf(category);
      dhikr = pool[_random.nextInt(pool.length)];
      if (!recent.contains(_duaKey(category, dhikr))) break;
    }
    return _Reminder(
      key: _duaKey(category, dhikr),
      isHadith: false,
      arabic: dhikr.text,
      source: category.name,
      onOpen: (context) => AdkarReaderScreen.show(
        context,
        category: category,
        initialDhikrId: dhikr.id,
      ),
    );
  }

  static String _hadithKey(Hadith h) => 'h:${h.bookId}:${h.id}';
  static String _duaKey(AdkarCategory c, AdkarDhikr d) => 'd:${c.id}:${d.id}';

  /// `h:<bookId>` for a hadith key, `d` for a dua key.
  static String _sourceOfKey(String key) {
    final parts = key.split(':');
    return parts.first == 'h' && parts.length > 1 ? 'h:${parts[1]}' : 'd';
  }

  Future<List<String>> _readRecent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_recentKey) ?? _memoryRecent;
    } catch (_) {
      return _memoryRecent;
    }
  }

  Future<void> _remember(String key, List<String> recent) async {
    final next = [
      key,
      ...recent.where((k) => k != key),
    ].take(_recentMax).toList(growable: false);
    _memoryRecent = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentKey, next);
    } catch (_) {
      // Kept in memory only — variety still holds for this run.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: FutureBuilder<_Reminder?>(
        future: _reminder,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            // Fixed height: under loose constraints a bare Center would
            // stretch the card to the page bottom while it loads.
            return const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final reminder = snapshot.data;
          if (reminder == null) return const SizedBox.shrink();
          return _ReminderBody(reminder: reminder);
        },
      ),
    );
  }
}

/// The pick, already resolved to what the card shows.
class _Reminder {
  /// What the recent-picks history remembers it by — see `_hadithKey` and
  /// `_duaKey`.
  final String key;
  final bool isHadith;
  final String arabic;

  /// The hadith's reference ("Sahih al-Bukhari 1") or the dua's Hisnul
  /// Muslim chapter name.
  final String source;

  /// Opens the full hadith/dua where it lives; null when it can't be
  /// resolved to a destination.
  final void Function(BuildContext context)? onOpen;

  const _Reminder({
    required this.key,
    required this.isHadith,
    required this.arabic,
    required this.source,
    required this.onOpen,
  });
}

class _ReminderBody extends StatelessWidget {
  final _Reminder reminder;

  const _ReminderBody({required this.reminder});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final onOpen = reminder.onOpen;

    return InkWell(
      onTap: onOpen == null ? null : () => onOpen(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AccentTile(
                  child: Icon(
                    FlutterRemix.double_quotes_l,
                    size: AppIconSize.listInline,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                StatusPill(
                  label: reminder.isHadith
                      ? l10n.commonHadith
                      : l10n.dailyReminderDua,
                  tone: StatusTone.primary,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              reminder.arabic,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: ReadingType.arabicStrong.copyWith(
                color: scheme.onSurface,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              reminder.source,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
