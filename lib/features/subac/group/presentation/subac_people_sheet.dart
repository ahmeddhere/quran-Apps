import 'package:flutter/material.dart';

import '../group_subac_state.dart';
import 'group_subac_strings.dart';

/// What Subac AI was opened for: the reader alone with the recorded
/// reciter, a group of [SubacTogether.people] to gather, or a group to join
/// by code.
sealed class SubacPeopleChoice {
  const SubacPeopleChoice();
}

class SubacAlone extends SubacPeopleChoice {
  const SubacAlone();
}

class SubacTogether extends SubacPeopleChoice {
  final int people;

  const SubacTogether(this.people);
}

class SubacJoin extends SubacPeopleChoice {
  const SubacJoin();
}

/// Subac AI's first question: how many people. One is the reader with the
/// reciter, as Subac has always been; more opens a group Subac for that
/// many. Someone given a code joins from here too.
class SubacPeopleSheet extends StatefulWidget {
  const SubacPeopleSheet({super.key});

  /// Null when dismissed.
  static Future<SubacPeopleChoice?> show(BuildContext context) =>
      showModalBottomSheet<SubacPeopleChoice>(
        context: context,
        showDragHandle: true,
        builder: (_) => const SubacPeopleSheet(),
      );

  @override
  State<SubacPeopleSheet> createState() => _SubacPeopleSheetState();
}

class _SubacPeopleSheetState extends State<SubacPeopleSheet> {
  int _people = 1;

  @override
  Widget build(BuildContext context) {
    final t = GroupSubacStrings.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.howMany,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var n = 1; n <= GroupSubacState.maxCapacity; n++)
                  ChoiceChip(
                    label: Text('$n'),
                    selected: _people == n,
                    onSelected: (_) => setState(() => _people = n),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _people == 1 ? t.aloneHint : t.togetherHint(_people),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(
                context,
              ).pop(_people == 1 ? const SubacAlone() : SubacTogether(_people)),
              child: Text(t.next),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(const SubacJoin()),
              child: Text(t.haveCode),
            ),
          ],
        ),
      ),
    );
  }
}
