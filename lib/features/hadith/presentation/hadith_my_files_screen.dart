import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';

/// "ملفاتي" — where saved hadiths would live, grouped into folders (see
/// the bottom sheet's "إنشاء مجلد جديد"). There's no folder storage behind
/// either yet, so this is an honest empty state rather than a screen that
/// pretends to list saved hadiths it doesn't have.
class HadithMyFilesScreen extends StatelessWidget {
  const HadithMyFilesScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const HadithMyFilesScreen()));
  }

  @override
  Widget build(BuildContext context) {
    // No Arabic content here — only localized chrome — so nothing is pinned
    // right-to-left: it reads in the interface language's own direction.
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.hadithMyFiles)),
      body: SheetBody(
        child: EmptyState(
          icon: FlutterRemix.folder_line,
          title: context.l10n.hadithNoSavedFiles,
          subtitle: context.l10n.hadithNoSavedFilesHint,
        ),
      ),
    );
  }
}
