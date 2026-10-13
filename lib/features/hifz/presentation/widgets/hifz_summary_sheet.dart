import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../data/hifz_controller.dart';
import '../../domain/hifz_lesson.dart';
import 'macalin_intro_sheet.dart' show MacalinLegendDot;

/// The end of a Macalin lesson: how many ayahs were memorised, each ayah's
/// number in the colour of its ring on the page, and what to do next —
/// another pass over the weak ones, or Done, which clears the page's marks.
/// Dismissing the sheet leaves the marks on the page; the player bar's Stop
/// clears them later.
Future<void> showHifzSummarySheet(BuildContext context, HifzController hifz) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (_) => _HifzSummarySheet(hifz: hifz),
  );
}

class _HifzSummarySheet extends StatelessWidget {
  final HifzController hifz;

  const _HifzSummarySheet({required this.hifz});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final grades = hifz.grades;
    final ayahs = hifz.ayahs;
    final memorised = ayahs
        .where((a) => grades[(a.ayah.surah, a.ayah.ayah)] != HifzAyahGrade.weak)
        .length;
    final weak = hifz.weakAyahs;

    Color colorOf(HifzAyahGrade? g) => switch (g) {
          HifzAyahGrade.good => colors.success,
          HifzAyahGrade.retried => colors.warning,
          HifzAyahGrade.weak => scheme.error,
          null => scheme.outline,
        };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.sm,
          AppSpacing.xl,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.hifzLessonSummary(memorised, ayahs.length),
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final a in ayahs)
                    _AyahChip(
                      number: a.ayah.ayah,
                      color: colorOf(grades[(a.ayah.surah, a.ayah.ayah)]),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.xs,
              children: [
                MacalinLegendDot(color: colors.success, label: l10n.macalinLegendRight),
                MacalinLegendDot(color: colors.warning, label: l10n.macalinLegendAlmost),
                MacalinLegendDot(color: scheme.error, label: l10n.macalinLegendPractice),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (weak.isNotEmpty) ...[
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    unawaited(hifz.startWeak());
                  },
                  icon: const Icon(FlutterRemix.restart_line),
                  label: Text(l10n.hifzRepeatWeak),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            SizedBox(
              height: 52,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  unawaited(hifz.stop());
                },
                child: Text(l10n.hifzDone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An ayah number in a ring of its grade's colour, as on the page.
class _AyahChip extends StatelessWidget {
  final int number;
  final Color color;

  const _AyahChip({required this.number, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2.5),
      ),
      child: Text(
        _arabicDigits(number),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
      ),
    );
  }

  static String _arabicDigits(int n) =>
      n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();
}
