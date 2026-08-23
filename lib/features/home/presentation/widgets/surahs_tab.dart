import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/presentation/widgets/surah_row.dart';

/// The Surahs in canonical order. Juz' live in their own tab.
class SurahsTab extends StatelessWidget {
  final ValueChanged<int> onOpenPage;

  const SurahsTab({super.key, required this.onOpenPage});

  @override
  Widget build(BuildContext context) {
    final surahs = context.read<QuranMetadataRepository>().getSurahs();

    return ListView.separated(
      itemCount: surahs.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final surah = surahs[index];
        return SurahRow(surah: surah, onTap: () => onOpenPage(surah.startPage));
      },
    );
  }
}
