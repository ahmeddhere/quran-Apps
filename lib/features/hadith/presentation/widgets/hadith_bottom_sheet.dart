import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import 'action_button.dart';

/// The reader's own menu — six full-width [ActionButton]s over a dimmed,
/// rounded-top sheet (chrome from `ThemeData.bottomSheetTheme`, the same
/// sheet every menu in the app opens as; see `showAppMenu`).
///
/// Opened from the reader's app bar / a tap on the page, matching the
/// reference design.
Future<void> showHadithBottomSheet(
  BuildContext context, {
  required VoidCallback onSearchInBook,
  required VoidCallback onTableOfContents,
  required VoidCallback onGoToHadithNumber,
  required VoidCallback onCopyTakhrij,
  required VoidCallback onShare,
  required VoidCallback onCreateFolder,
}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (context) => _HadithBottomSheet(
      onSearchInBook: onSearchInBook,
      onTableOfContents: onTableOfContents,
      onGoToHadithNumber: onGoToHadithNumber,
      onCopyTakhrij: onCopyTakhrij,
      onShare: onShare,
      onCreateFolder: onCreateFolder,
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

class _HadithBottomSheet extends StatelessWidget {
  final VoidCallback onSearchInBook;
  final VoidCallback onTableOfContents;
  final VoidCallback onGoToHadithNumber;
  final VoidCallback onCopyTakhrij;
  final VoidCallback onShare;
  final VoidCallback onCreateFolder;

  const _HadithBottomSheet({
    required this.onSearchInBook,
    required this.onTableOfContents,
    required this.onGoToHadithNumber,
    required this.onCopyTakhrij,
    required this.onShare,
    required this.onCreateFolder,
  });

  /// Closes the sheet before running [action] — the same rule
  /// `showHadithActionSheet` follows, so an action that opens its own
  /// dialog/sheet (search, jump-to-number, the folder-name prompt) never
  /// races this one for the screen.
  static void _selectAndClose(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    // Localized actions only, so no right-to-left pin: the sheet reads in
    // the interface language's own direction.
    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.xl,
          right: AppSpacing.xl,
          top: AppSpacing.sm,
          bottom: bottomInset + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ActionButton(
              label: context.l10n.hadithSearchInThisBook,
              icon: FlutterRemix.search_line,
              onTap: () => _selectAndClose(context, onSearchInBook),
            ),
            const SizedBox(height: AppSpacing.md),
            ActionButton(
              label: context.l10n.hadithTableOfContents,
              icon: FlutterRemix.list_check,
              onTap: () => _selectAndClose(context, onTableOfContents),
            ),
            const SizedBox(height: AppSpacing.md),
            ActionButton(
              label: context.l10n.hadithGoToNumber,
              icon: FlutterRemix.numbers_line,
              onTap: () => _selectAndClose(context, onGoToHadithNumber),
            ),
            const SizedBox(height: AppSpacing.md),
            ActionButton(
              label: context.l10n.hadithCopyTakhrij,
              icon: FlutterRemix.file_copy_line,
              onTap: () => _selectAndClose(context, onCopyTakhrij),
            ),
            const SizedBox(height: AppSpacing.md),
            ActionButton(
              label: context.l10n.hadithShare,
              icon: FlutterRemix.share_forward_line,
              onTap: () => _selectAndClose(context, onShare),
            ),
            const SizedBox(height: AppSpacing.md),
            ActionButton(
              label: context.l10n.hadithCreateFolder,
              icon: FlutterRemix.folder_add_line,
              onTap: () => _selectAndClose(context, onCreateFolder),
            ),
          ],
        ),
      ),
    );
  }
}
