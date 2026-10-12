import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reading_typography.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../l10n/l10n.dart';
import '../../../adkar/domain/adkar.dart';
import '../../../adkar/presentation/adkar_provider.dart';
import '../../../adkar/presentation/adkar_reader_screen.dart';
import '../../../hadith/presentation/hadith_page.dart';
import '../../../hadith/presentation/hadith_provider.dart';
import '../../../hadith/presentation/isnad_parser.dart';
import '../../../quran/presentation/widgets/reader_bottom_nav.dart';

/// Thaakiratal Yowm — "Today's Reminder": one hadith or one dua, drawn
/// from what the app already bundles (`assets/hadith.db`'s Sahih
/// al-Bukhari/Muslim through [HadithProvider.dailyHadith], and the Hisnul
/// Muslim catalog [AdkarProvider] already holds), never a list of its own.
///
/// A fresh pick is made each time the screen is opened, and it stays put
/// while that screen is showing. Only the Arabic text is shown.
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

  @override
  void initState() {
    super.initState();
    _reminder = _load(Random().nextInt(0x7fffffff));
  }

  Future<_Reminder?> _load(int seed) async {
    final preferHadith = seed.isEven;
    final index = seed >> 1;

    final hadithProvider = context.read<HadithProvider>();
    final dua = _duaFor(context.read<AdkarProvider>().categories, index);

    if (!preferHadith && dua != null) return dua;
    final hadith = await hadithProvider.dailyHadith(index);
    if (hadith != null) {
      final book = hadithProvider.books
          .where((b) => b.id == hadith.bookId)
          .firstOrNull;
      return _Reminder(
        isHadith: true,
        arabic: matnTextOf(hadith),
        source: hadith.reference,
        onOpen: book == null
            ? null
            : (context) => HadithPage.show(
                context,
                book: book,
                initialHadithId: hadith.id,
                onSwitchDestination: widget.onSwitchDestination,
              ),
      );
    }
    return dua;
  }

  _Reminder? _duaFor(List<AdkarCategory> categories, int index) {
    final all = [
      for (final category in categories)
        for (final dhikr in category.items) (category, dhikr),
    ];
    if (all.isEmpty) return null;
    final short = all
        .where((e) => e.$2.text.length <= DailyReminderCard._duaMaxLength)
        .toList();
    final pool = short.isEmpty ? all : short;
    final (category, dhikr) = pool[index % pool.length];
    return _Reminder(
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
            return const Center(child: CircularProgressIndicator());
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
  final bool isHadith;
  final String arabic;

  /// The hadith's reference ("Sahih al-Bukhari 1") or the dua's Hisnul
  /// Muslim chapter name.
  final String source;

  /// Opens the full hadith/dua where it lives; null when it can't be
  /// resolved to a destination.
  final void Function(BuildContext context)? onOpen;

  const _Reminder({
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
