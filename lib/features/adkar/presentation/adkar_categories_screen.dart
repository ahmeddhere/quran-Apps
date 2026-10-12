import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../hadith/presentation/hadith_reader_colors.dart';
import 'adkar_provider.dart';
import 'adkar_reader_screen.dart';
import 'adkar_search_screen.dart';
import 'widgets/adkar_category_row.dart';

/// The 132 Hisnul Muslim topics, in book order — the Adkar feature's home
/// screen, reached from Tools. A plain [AppBar] and a [TabBar] switch
/// between the catalog and Favorites — the same tabbed-sheet pattern the
/// reader's own Index already uses, rather than a bespoke toggle.
///
/// On the Hadith reader's paper ([HadithReaderColors]), so the catalog and
/// the reader it opens read as one surface. Unlike the Hadith screens, the
/// list's *layout* follows the interface language — left-to-right in Somali
/// and English, right-to-left in Arabic — because its chrome (title, tabs,
/// "N duas", the star) is interface text. Only each topic's Arabic name is
/// pinned right-to-left; see [AdkarCategoryRow].
class AdkarCategoriesScreen extends StatelessWidget {
  const AdkarCategoriesScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AdkarCategoriesScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.adkarTitle),
          actions: [
            IconButton(
              icon: const Icon(FlutterRemix.search_line),
              tooltip: context.l10n.commonSearch,
              onPressed: () => AdkarSearchScreen.show(context),
            ),
          ],
          // Tabs set in the navy frame: white for the selected one, muted
          // white for the other, a white underline — no divider, so the bar
          // meets the white sheet cleanly.
          bottom: TabBar(
            labelColor: AppColors.of(context).onFrame,
            unselectedLabelColor: AppColors.of(context).onFrameMuted,
            indicatorColor: AppColors.of(context).onFrame,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: Colors.transparent,
            tabs: [
              Tab(text: context.l10n.adkarAllDhikr),
              Tab(text: context.l10n.adkarFavorites),
            ],
          ),
        ),
        body: const SheetBody(
          child: TabBarView(children: [_CategoriesList(), _FavoritesList()]),
        ),
      ),
    );
  }
}

/// The pills' gutter — the same as the Hadith فهرس's list.
const EdgeInsets _listPadding = EdgeInsets.fromLTRB(
  AppSpacing.xl,
  AppSpacing.lg,
  AppSpacing.xl,
  AppSpacing.xl,
);

class _CategoriesList extends StatelessWidget {
  const _CategoriesList();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdkarProvider>();

    return ListView.separated(
      padding: _listPadding,
      itemCount: provider.categories.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final category = provider.categories[index];
        return AdkarCategoryRow(
          number: index + 1,
          name: category.name,
          subtitle: context.l10n.adkarDuasCount(category.items.length),
          favorite: provider.isFavoriteCategory(category.id),
          onTap: () => AdkarReaderScreen.show(context, category: category),
          onToggleFavorite: () => provider.toggleCategoryFavorite(category.id),
        );
      },
    );
  }
}

/// The favorited Duas — laid out with the exact same [AdkarCategoryRow]
/// "All Dhikr" uses, one row per favorited category and nothing finer, so
/// a Dua reads the same way here as it does everywhere else in this
/// feature rather than exploding into its individual duas.
class _FavoritesList extends StatelessWidget {
  const _FavoritesList();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdkarProvider>();
    final favorites = provider.favorites;

    if (favorites.isEmpty) {
      return EmptyState(
        icon: FlutterRemix.star_line,
        title: context.l10n.adkarNoFavorites,
        subtitle: context.l10n.adkarNoFavoritesHint,
      );
    }

    return ListView.separated(
      padding: _listPadding,
      itemCount: favorites.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final category = favorites[index];
        return AdkarCategoryRow(
          number: index + 1,
          name: category.name,
          subtitle: context.l10n.adkarDuasCount(category.items.length),
          favorite: true,
          onTap: () => AdkarReaderScreen.show(context, category: category),
          onToggleFavorite: () => provider.toggleCategoryFavorite(category.id),
        );
      },
    );
  }
}
