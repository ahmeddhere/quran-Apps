import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reading_typography.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/hadith_scholarly.dart';
import '../hadith_provider.dart';
import '../hadith_reader_colors.dart';
import 'narrator_verdict.dart';

/// Narrator [narratorId]'s profile as `sunnah_narrators` records it — names,
/// lineage, kunya, verdict, طبقة, death year, residence — and what the
/// critics said (`sunnah_narrator_critic_opinions`), in sunnah.com's order.
/// A narrator with no profile on file gets [showNarratorInfoSheet]'s honest
/// "nothing on file" under [fallbackName].
Future<void> showNarratorProfileSheet(
  BuildContext context, {
  required int narratorId,
  required String fallbackName,
}) async {
  final provider = context.read<HadithProvider>();
  final profile = await provider.narrator(narratorId);
  if (!context.mounted) return;
  if (profile == null) return showNarratorInfoSheet(context, fallbackName);
  final opinions = await provider.criticOpinions(narratorId);
  if (!context.mounted) return;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HadithReaderColors.of(context).surface,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, controller) => Directionality(
        textDirection: TextDirection.rtl,
        child: _NarratorProfileBody(
          profile: profile,
          opinions: opinions,
          controller: controller,
        ),
      ),
    ),
  );
}

class _NarratorProfileBody extends StatelessWidget {
  final NarratorProfile profile;
  final List<NarratorCriticOpinion> opinions;
  final ScrollController controller;

  const _NarratorProfileBody({
    required this.profile,
    required this.opinions,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final name = profile.name ?? profile.nameEn ?? '';
    final accent = profile.isCompanion ? colors.companion : colors.narrator;
    final collections = [
      if (profile.inBukhari) 'أخرج له البخاري',
      if (profile.inMuslim) 'أخرج له مسلم',
    ];
    // Short facts in a two-column grid; long ones across the full width.
    final tiles = [
      if (profile.kunya case final v?) ('الكنية', v),
      if (profile.generation case final v?) ('الطبقة', '$v'),
      if (profile.birthYear case final v?) ('المولد', '$v هـ'),
      if (profile.deathYear case final v?) ('الوفاة', '$v هـ'),
      if (profile.deathPlace case final v?) ('مكان الوفاة', v),
      if (profile.residence case final v?) ('بلد الإقامة', v),
      if (profile.epithet case final v?) ('اللقب', v),
    ];
    final wide = [
      if (profile.lineage case final v?) ('الاسم الكامل', v),
      if (profile.altName case final v?) ('ويقال', v),
      if (profile.nasab case final v?) ('النسب والنسبة', v),
      if (profile.notes case final v?) ('شيوخه والرواة عنه', v),
    ];

    return ListView(
      key: const Key('narrator-profile'),
      controller: controller,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.sm,
        AppSpacing.xl,
        AppSpacing.xxxl,
      ),
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: colors.onSurfaceMuted.withValues(alpha: 0.4),
              borderRadius: AppRadius.pill,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        // Header: an initial, the name, the verdict.
        Center(
          child: Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: accent, width: 2),
            ),
            child: Text(
              name.isEmpty ? '' : name.characters.first,
              style: ReadingType.arabicTitle.copyWith(color: accent),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          name,
          textAlign: TextAlign.center,
          style: ReadingType.arabicTitle.copyWith(
            color: colors.onSurface,
            height: 1.5,
          ),
        ),
        if (profile.nameEn case final en?)
          Text(
            en,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceMuted,
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            NarratorVerdictBadge(profile: profile, large: true),
            for (final c in collections)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs + 2,
                ),
                decoration: BoxDecoration(
                  borderRadius: AppRadius.pill,
                  border: Border.all(color: colors.onSurfaceMuted),
                ),
                child: Text(
                  c,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
          ],
        ),
        if (tiles.isNotEmpty || wide.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          LayoutBuilder(
            builder: (context, constraints) {
              final half = (constraints.maxWidth - AppSpacing.md) / 2;
              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final (label, value) in tiles)
                    _InfoTile(width: half, label: label, value: value),
                  for (final (label, value) in wide)
                    _InfoTile(
                      width: constraints.maxWidth,
                      label: label,
                      value: value,
                    ),
                ],
              );
            },
          ),
        ],
        if (opinions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xxl),
          Row(
            children: [
              Text(
                'الجرح والتعديل',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '(${opinions.length})',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceMuted,
                ),
              ),
            ],
          ),
          for (final opinion in opinions) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: colors.chipFill,
                borderRadius: AppRadius.large,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (opinion.critic case final critic?)
                    Text(
                      critic,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (opinion.opinion case final text?) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.onChipFill,
                        height: 1.7,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  final double width;
  final String label;
  final String value;

  const _InfoTile({
    required this.width,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return Container(
      width: width,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.chipFill,
        borderRadius: AppRadius.medium,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              color: colors.onChipFill,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Opened by tapping a narrator's name in [NarratorSpan] when the data has
/// no profile to show for it, so this honestly says there's nothing on file
/// for [name] rather than inventing a biography.
Future<void> showNarratorInfoSheet(BuildContext context, String name) {
  return showModalBottomSheet<void>(
    context: context,
    // Localized chrome around one Arabic name: the sheet reads in the
    // interface language's direction, the name itself right-to-left.
    builder: (context) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.sm,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.lg),
            EmptyState(
              icon: FlutterRemix.user_line,
              title: context.l10n.hadithNoNarratorInfo,
              subtitle: context.l10n.hadithNoNarratorInfoBody,
            ),
          ],
        ),
      ),
    ),
  );
}
