import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../../domain/subac_recall.dart';
import '../group_subac_controller.dart';
import '../group_subac_reciter.dart';
import '../group_subac_state.dart';
import 'group_subac_strings.dart';

/// A group Subac's card on the Mushaf page: whose turn it is and on which
/// ayah; on this phone's turn, the ear's state and ✓; for the host, Skip;
/// at the end, how it went. Floats where solo Subac's pill does.
class GroupSubacReaderCard extends StatelessWidget {
  const GroupSubacReaderCard({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<GroupSubacController>();
    final reciter = context.watch<GroupSubacReciter>();
    final t = GroupSubacStrings.of(context);
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final mine = session.isMyTurn;
    final background = mine ? colors.actionFill : theme.colorScheme.surface;
    final ink = mine ? colors.onActionFill : theme.colorScheme.onSurface;

    final String title;
    String? subtitle;
    Widget? action;
    switch (session.phase) {
      case null || GroupSubacPhase.lobby:
        title = t.waitingForHost;
      case GroupSubacPhase.completed:
        title = t.finished;
        final grades = session.recallGrades.values;
        int count(SubacRecallGrade g) => grades.where((x) => x == g).length;
        if (grades.isNotEmpty) {
          subtitle = t.summary(
            count(SubacRecallGrade.good),
            count(SubacRecallGrade.fixed),
            count(SubacRecallGrade.hinted),
          );
        }
        action = TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.close),
        );
      case GroupSubacPhase.reciting:
        final ayah = session.currentAyah!;
        final surahs = context.read<QuranMetadataRepository>().getSurahs();
        final surah = surahs.where((s) => s.number == ayah.surah).firstOrNull;
        subtitle = t.ayah(
          surah?.localizedName(context.l10n) ?? '${ayah.surah}',
          ayah.ayah,
        );
        if (!mine) {
          title = t.turnOf(session.turnMember?.name ?? '');
          if (session.isHost) {
            action = TextButton(onPressed: session.skip, child: Text(t.skip));
          }
        } else if (reciter.manual) {
          title = t.yourTurn;
          action = FilledButton.tonal(
            onPressed: reciter.finishByHand,
            child: Text(t.done),
          );
        } else if (reciter.isBetweenTries) {
          title = t.sayAgain;
        } else {
          title = reciter.recallTry > 1 ? t.sayAgain : t.yourTurn;
          if (reciter.isListening) {
            subtitle = '${t.listening}  ·  $subtitle';
            action = IconButton.filledTonal(
              tooltip: t.done,
              icon: const Icon(Icons.check),
              onPressed: () => unawaited(reciter.finishTry()),
            );
          }
        }
    }

    return Semantics(
      liveRegion: true,
      child: Material(
        color: background,
        elevation: 3,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 10, 10),
          child: Row(
            children: [
              if (mine && reciter.isListening) ...[
                Icon(Icons.mic, color: ink),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(color: ink),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(color: ink),
                      ),
                  ],
                ),
              ),
              ?action,
            ],
          ),
        ),
      ),
    );
  }
}
