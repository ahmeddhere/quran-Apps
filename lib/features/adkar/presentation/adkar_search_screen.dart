import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/frame_search_field.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../hadith/presentation/hadith_reader_colors.dart';
import 'adkar_provider.dart';
import 'adkar_reader_screen.dart';

/// Searching across every dua's text and its category name at once, on a
/// screen of its own — mirrors `QuranSearchScreen`'s layout. No debounce:
/// the whole catalog (~700 short duas) is already in memory, so filtering
/// it on every keystroke is cheap. Right-to-left on the reader's paper,
/// like the rest of the Adkar screens.
class AdkarSearchScreen extends StatefulWidget {
  const AdkarSearchScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AdkarSearchScreen()));
  }

  @override
  State<AdkarSearchScreen> createState() => _AdkarSearchScreenState();
}

class _AdkarSearchScreenState extends State<AdkarSearchScreen> {
  final TextEditingController _field = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _clear() {
    _field.clear();
    setState(() {});
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdkarProvider>();
    final theme = Theme.of(context);
    final results = provider.search(_field.text);
    final colors = HadithReaderColors.of(context);

    // Follows the interface language like the catalog it searches (see
    // [AdkarCategoriesScreen]); each result's Arabic stays right-to-left.
    final arabicAlign = Directionality.of(context) == TextDirection.rtl
        ? TextAlign.right
        : TextAlign.left;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: const BackButtonIcon(),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: FrameSearchField(
          controller: _field,
          focusNode: _focus,
          hintText: context.l10n.adkarSearchHint,
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          SizedBox(
            width: AppSizes.minTapTarget,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _field,
              builder: (context, value, _) => value.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      icon: const Icon(FlutterRemix.close_line),
                      tooltip: context.l10n.commonClear,
                      onPressed: _clear,
                    ),
            ),
          ),
        ],
      ),
      body: SheetBody(
        child: _field.text.trim().isEmpty
            ? const SizedBox.shrink()
            : results.isEmpty
            ? Center(
                child: Text(
                  context.l10n.adkarNoResults,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                itemCount: results.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  indent: AppSpacing.xl,
                  endIndent: AppSpacing.xl,
                  color: colors.chipFill,
                ),
                itemBuilder: (context, index) {
                  final result = results[index];
                  return ListTile(
                    title: Text(
                      result.category.name,
                      textDirection: TextDirection.rtl,
                      textAlign: arabicAlign,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.accent,
                      ),
                    ),
                    subtitle: Text(
                      result.dhikr.text,
                      textDirection: TextDirection.rtl,
                      textAlign: arabicAlign,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface,
                        height: 1.7,
                      ),
                    ),
                    onTap: () => AdkarReaderScreen.show(
                      context,
                      category: result.category,
                      initialDhikrId: result.dhikr.id,
                    ),
                  );
                },
              ),
      ),
    );
  }
}
