import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../hifz/presentation/widgets/macalin_card.dart';
import '../../domain/subac_recall.dart';
import '../group_subac_controller.dart';
import '../group_subac_reciter.dart';
import '../group_subac_state.dart';
import 'group_subac_strings.dart';

/// A group Subac's card on the Mushaf page: whose turn it is and on which
/// ayah; on this phone's turn, the ear's state and ✓; for the host, Skip;
/// ✕ to stop; at the end, how it went. Floats where solo Subac's pill does.
///
/// Leaving the Mushaf from here (✕, or Close at the end) pops it with
/// `true`, which tells the session screen under it to leave as well.
class GroupSubacReaderCard extends StatelessWidget {
  const GroupSubacReaderCard({super.key});

  /// ✕: asks first. The host's stop ends the session for everyone; anyone
  /// else leaves it, which ends it too once fewer than two are left.
  static Future<void> _stop(
    BuildContext context,
    GroupSubacController session,
  ) async {
    final t = GroupSubacStrings.of(context);
    final navigator = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(session.isHost ? t.stopTitle : t.leaveTitle),
        content: Text(
          session.isHost
              ? t.stopBody
              : (session.state?.members.length ?? 0) <= 2
              ? t.leaveTwoBody
              : t.leaveBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t.stay),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(session.isHost ? t.stop : t.leave),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (session.isHost) session.end();
    navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<GroupSubacController>();
    final reciter = context.watch<GroupSubacReciter>();
    final t = GroupSubacStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mine = session.isMyTurn;

    // One short line — who, and which ayah — then icons, so the pill hides
    // as little of the page as solo Subac's does.
    final String line;
    Widget? mic;
    final children = <Widget>[];
    switch (session.phase) {
      case null || GroupSubacPhase.lobby:
        line = t.waitingForHost;
      case GroupSubacPhase.completed:
        final grades = session.recallGrades.values;
        int count(SubacRecallGrade g) => grades.where((x) => x == g).length;
        line = grades.isEmpty
            ? t.finished
            : t.summary(
                count(SubacRecallGrade.good),
                count(SubacRecallGrade.fixed),
                count(SubacRecallGrade.hinted),
              );
        children.add(
          MacalinRoundButton(
            icon: Icons.check,
            tooltip: t.close,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        );
      case GroupSubacPhase.reciting:
        final number = session.currentAyah!.ayah;
        if (!mine) {
          line = '${session.turnMember?.name ?? ''} · $number';
          if (session.isHost) {
            children.add(
              IconButton(
                tooltip: t.skip,
                onPressed: session.skip,
                icon: const Icon(Icons.skip_next),
              ),
            );
          }
        } else {
          final again = reciter.isBetweenTries || reciter.recallTry > 1;
          line = '${again ? t.sayAgain : t.yourTurn} · $number';
          if (reciter.manual) {
            children.add(
              MacalinRoundButton(
                icon: Icons.check,
                tooltip: t.done,
                onPressed: reciter.finishByHand,
              ),
            );
          } else if (reciter.isListening) {
            mic = MacalinListeningMic(
              level: reciter.voiceLevel,
              label: t.listening,
            );
            children.add(
              MacalinRoundButton(
                icon: Icons.check,
                tooltip: t.done,
                onPressed: () => unawaited(reciter.finishTry()),
              ),
            );
          }
        }
    }

    final text = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 200),
        child: Text(
          line,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            color: mine ? scheme.primary : scheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      liveRegion: true,
      label: line,
      child: MacalinPillShell(
        children: [
          ?mic,
          text,
          ...children,
          if (session.phase != GroupSubacPhase.completed)
            MacalinStopButton(onStop: () => unawaited(_stop(context, session))),
        ],
      ),
    );
  }
}
