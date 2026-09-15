import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../quran/domain/juz.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/presentation/widgets/juz_tile.dart';

/// The 30 Juz', each showing its eight Maqra' and the Jalad each opens in.
class JuzTab extends StatelessWidget {
  /// A specific page inside a Juz' — a Maqra' or a Jalad row. Plain page
  /// navigation: Subac begins at that page's first ayah.
  final ValueChanged<int> onOpenPage;

  /// A whole Juz' — its header row. Subac begins at the Juz's opening verse.
  final ValueChanged<Juz> onOpenJuz;

  const JuzTab({super.key, required this.onOpenPage, required this.onOpenJuz});

  @override
  Widget build(BuildContext context) {
    final metadata = context.read<QuranMetadataRepository>();
    final juzList = metadata.getJuzList();

    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      itemCount: juzList.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final juz = juzList[index];
        return JuzTile(
          key: ValueKey(juz.number),
          juz: juz,
          maqraList: metadata.getMaqraForJuz(juz.number),
          jaladFor: metadata.getJalad,
          onOpenPage: onOpenPage,
          onOpenJuz: onOpenJuz,
        );
      },
    );
  }
}
