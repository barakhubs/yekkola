import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/api_error_text.dart';
import '../data/catalog_repository.dart';
import 'catalog_providers.dart';
import 'catalog_providers.dart' as catalog show SearchController;
import 'explore_screen.dart';
import 'widgets/catalog_widgets.dart';

/// Search and filters (PRD-04 FR-02, FR-03): text, price, language and sort; the API filters and sorts.
/// The first page of each search stays on the phone; more load on scroll.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initial = const CourseQuery(), this.isTab = false});

  final CourseQuery initial;

  /// The search tab: categories to browse until something is searched or filtered.
  final bool isTab;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late CourseQuery _query = widget.initial;
  late final _text = TextEditingController(text: widget.initial.q);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _set(CourseQuery query) => setState(() => _query = query);

  /// Back to the categories (search tab only).
  void _reset() {
    _text.clear();
    _set(const CourseQuery());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The tab's browse view loads no courses: nothing is fetched until a search or filter.
    final browsing = widget.isTab && _query.isEmpty;
    final results = browsing ? null : ref.watch(searchProvider(_query));
    catalog.SearchController controller() => ref.read(searchProvider(_query).notifier);

    final sorts = {
      'relevance': l10n.sortRelevance,
      'popular': l10n.sortPopular,
      'newest': l10n.sortNewest,
      'rating': l10n.sortRating,
      'price_asc': l10n.sortPriceAsc,
      'price_desc': l10n.sortPriceDesc,
    };

    return PopScope(
      // On the search tab, back from results returns to the categories rather than leaving the app.
      canPop: !widget.isTab || browsing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _reset();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: widget.isTab && !browsing
              ? IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _reset,
                )
              : null,
          titleSpacing: widget.isTab && browsing ? 16 : 0,
          title: TextField(
            controller: _text,
            autofocus: !widget.isTab && widget.initial.isEmpty,
            textInputAction: TextInputAction.search,
            style: Theme.of(context).textTheme.bodyLarge,
            decoration: InputDecoration(
              hintText: l10n.catalogSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _text.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: l10n.commonClear,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _text.clear();
                        _set(_query.copyWith(q: ''));
                      },
                    ),
              isDense: true,
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainer,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(24)),
                borderSide: BorderSide.none,
              ),
              enabledBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(24)),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (q) => _set(_query.copyWith(q: q)),
          ),
          actions: [
            PopupMenuButton<String>(
              tooltip: l10n.sortLabel,
              icon: const Icon(Icons.sort),
              initialValue: _query.sort ?? 'relevance',
              onSelected: (sort) =>
                  _set(sort == 'relevance' ? _query.copyWith(clearSort: true) : _query.copyWith(sort: sort)),
              itemBuilder: (_) => [
                for (final entry in sorts.entries) PopupMenuItem(value: entry.key, child: Text(entry.value)),
              ],
            ),
          ],
        ),
        body: results == null
            ? _Browse(onPick: _set)
            : NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  // Only the results list, not the horizontal filter row.
                  if (n.depth == 0 && n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 400) {
                    controller().loadMore();
                  }
                  return false;
                },
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(
                          children: [
                            _Filter(
                              label: l10n.filterFree,
                              selected: _query.price == 'free',
                              onTap: (on) =>
                                  _set(on ? _query.copyWith(price: 'free') : _query.copyWith(clearPrice: true)),
                            ),
                            _Filter(
                              label: l10n.filterPaid,
                              selected: _query.price == 'paid',
                              onTap: (on) =>
                                  _set(on ? _query.copyWith(price: 'paid') : _query.copyWith(clearPrice: true)),
                            ),
                            _Filter(
                              label: l10n.courseLanguageFr,
                              selected: _query.language == 'fr',
                              onTap: (on) =>
                                  _set(on ? _query.copyWith(language: 'fr') : _query.copyWith(clearLanguage: true)),
                            ),
                            _Filter(
                              label: l10n.courseLanguageEn,
                              selected: _query.language == 'en',
                              onTap: (on) =>
                                  _set(on ? _query.copyWith(language: 'en') : _query.copyWith(clearLanguage: true)),
                            ),
                            if (_query.category != null)
                              _Filter(
                                label: _query.categoryName ?? l10n.filterCategory,
                                selected: true,
                                onTap: (_) => _set(_query.copyWith(clearCategory: true)),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (results.fetchedAt != null && results.error != null && results.courses.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(apiErrorText(l10n, results.error!)),
                        ),
                      ),
                    if (results.loading)
                      const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
                    else if (results.courses.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              results.error?.isNetwork ?? false ? l10n.offlineNothing : l10n.catalogNoResults,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Text(l10n.catalogResults(results.total)),
                        ),
                      ),
                      SliverList.builder(
                        itemCount: results.courses.length,
                        itemBuilder: (context, i) => courseTile(context, results.courses[i]),
                      ),
                      if (results.loadingMore)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        ),
                      if (results.loadMoreError != null)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Text(apiErrorText(l10n, results.loadMoreError!), textAlign: TextAlign.center),
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  onPressed: () => controller().retryMore(),
                                  child: Text(l10n.commonRetry),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _Filter extends StatelessWidget {
  const _Filter({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final void Function(bool selected) onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: FilterChip(label: Text(label), selected: selected, onSelected: onTap),
  );
}

/// What the search tab shows before a search: free courses first, then every category.
class _Browse extends ConsumerWidget {
  const _Browse({required this.onPick});

  final void Function(CourseQuery query) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final categoriesValue = ref.watch(categoriesProvider);
    final categories = categoriesValue.value?.data ?? const [];

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.card_giftcard_rounded, size: 18),
                label: Text(l10n.catalogFree),
                onPressed: () => onPick(const CourseQuery(price: 'free')),
              ),
              ActionChip(
                avatar: const Icon(Icons.trending_up_rounded, size: 18),
                label: Text(l10n.catalogPopular),
                onPressed: () => onPick(const CourseQuery(sort: 'popular')),
              ),
              ActionChip(
                avatar: const Icon(Icons.fiber_new_outlined, size: 18),
                label: Text(l10n.catalogNew),
                onPressed: () => onPick(const CourseQuery(sort: 'newest')),
              ),
            ],
          ),
        ),
        if (categoriesValue case AsyncError() when categories.isEmpty)
          CachedView(
            value: categoriesValue,
            onRetry: () => ref.invalidate(categoriesProvider),
            builder: (_, _) => const SizedBox.shrink(),
          ),
        if (categoriesValue.value case final cached?) OfflineNotice(cached: cached),
        if (categories.isNotEmpty) ...[
          SectionHeader(title: l10n.searchBrowse),
          for (final category in categories)
            ListTile(
              title: Text(category.name, style: theme.textTheme.bodyLarge),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onPick(CourseQuery(category: category.slug, categoryName: category.name)),
            ),
        ],
      ],
    );
  }
}
