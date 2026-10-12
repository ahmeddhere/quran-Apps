import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../l10n/l10n.dart';
import '../../../tags/domain/hadith_tag_repository.dart';
import '../../../tags/domain/tag.dart';
import '../../../tags/presentation/tag_provider.dart';
import '../../../tags/presentation/widgets/new_tag_dialog.dart';

/// The sheet a long-pressed hadith's Tag icon opens: every tag as a
/// checkbox, and a way to create a new one — checking a box links the
/// hadith to that tag immediately, no separate save step.
///
/// Mirrors `TagPickerSheet` exactly, scoped to a single [hadithId] instead
/// of a surah/ayah/page triple — the two share the same [Tag] pool via
/// [TagProvider], just a different link table underneath
/// ([HadithTagRepository] instead of `TagRepository`'s ayah methods).
class HadithTagPickerSheet extends StatefulWidget {
  final int hadithId;

  /// The hadith's stable `Hadith.hadithKey`, stored with each tag link.
  final String? hadithKey;

  const HadithTagPickerSheet({
    super.key,
    required this.hadithId,
    this.hadithKey,
  });

  static Future<void> show(
    BuildContext context, {
    required int hadithId,
    String? hadithKey,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) =>
          HadithTagPickerSheet(hadithId: hadithId, hadithKey: hadithKey),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
  }

  @override
  State<HadithTagPickerSheet> createState() => _HadithTagPickerSheetState();
}

class _HadithTagPickerSheetState extends State<HadithTagPickerSheet> {
  /// Ids of the tags this hadith currently carries. Null until the initial
  /// lookup lands, which gates the checkboxes on a spinner rather than
  /// flashing every box unchecked for a frame.
  Set<int>? _checkedTagIds;

  @override
  void initState() {
    super.initState();
    _loadCheckedTags();
  }

  Future<void> _loadCheckedTags() async {
    final tags = await context.read<HadithTagRepository>().getTagsForHadith(
      widget.hadithId,
    );
    if (!mounted) return;
    setState(() => _checkedTagIds = {for (final tag in tags) tag.id!});
  }

  Future<void> _toggle(Tag tag, bool checked) async {
    final checkedIds = _checkedTagIds;
    if (checkedIds == null || tag.id == null) return;

    setState(() {
      if (checked) {
        checkedIds.add(tag.id!);
      } else {
        checkedIds.remove(tag.id!);
      }
    });

    try {
      final repository = context.read<HadithTagRepository>();
      if (checked) {
        await repository.tagHadith(
          tagId: tag.id!,
          hadithId: widget.hadithId,
          hadithKey: widget.hadithKey,
        );
      } else {
        await repository.untagHadith(tagId: tag.id!, hadithId: widget.hadithId);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (checked) {
          checkedIds.remove(tag.id!);
        } else {
          checkedIds.add(tag.id!);
        }
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.commonCouldNotSaveTag(tag.name))),
        );
    }
  }

  Future<void> _openNewTagDialog() async {
    final tag = await NewTagDialog.show(context);
    if (!mounted || tag == null || tag.id == null) return;

    // Creating a tag from this sheet is always in service of tagging the
    // hadith that opened it — there is no reason a reader would open this
    // dialog and not want the result applied.
    setState(() => _checkedTagIds?.add(tag.id!));
    await context.read<HadithTagRepository>().tagHadith(
      tagId: tag.id!,
      hadithId: widget.hadithId,
      hadithKey: widget.hadithKey,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tags = context.watch<TagProvider>().tags;
    final checkedIds = _checkedTagIds;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset + AppSpacing.sm),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.sm,
                ),
                child: Text(
                  context.l10n.commonTags,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (checkedIds == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: LoadingView(),
                )
              else ...[
                if (tags.isEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xl,
                    ),
                    child: Text(
                      context.l10n.commonNoTagsYet,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                for (final tag in tags)
                  CheckboxListTile(
                    key: ValueKey('hadith_tag_option_${tag.id}'),
                    value: checkedIds.contains(tag.id),
                    onChanged: (checked) => _toggle(tag, checked ?? false),
                    title: Text(tag.name),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
              ],
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  FlutterRemix.add_line,
                  size: AppIconSize.listInline,
                ),
                title: Text(context.l10n.commonNewTag),
                onTap: _openNewTagDialog,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
