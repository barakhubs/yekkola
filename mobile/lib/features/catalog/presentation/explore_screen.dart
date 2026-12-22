import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../learning/presentation/learning_providers.dart';
import '../data/catalog_repository.dart';
import 'catalog_labels.dart';
import 'catalog_providers.dart';
import 'widgets/catalog_widgets.dart';

/// Home (PRD-04 FR-01–03): greeting, search, the free-courses banner, the student's courses in progress,
/// categories and the featured shelves. Read from the phone's copy first, refreshed online; pull to refresh.
class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final featured = ref.watch(featuredProvider);
    final categories = ref.watch(categoriesProvider);
    final auth = ref.watch(authControllerProvider);
    final firstName = auth is SignedIn ? (auth.user.name ?? '').trim().split(RegExp(r'\s+')).first : '';

    Future<void> refresh() async {
      ref.read(catalogRefreshProvider.notifier).pull();
      await ref.read(featuredProvider.future).then((_) {}, onError: (_) {});
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              firstName.isEmpty ? l10n.navHome : l10n.exploreGreeting(firstName),
                              style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          // Guests browse freely; signing in is one tap away.
                          if (auth is SignedOut)
                            FilledButton.tonal(
                              // The theme's full-width buttons have no width limit in a Row.
                              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                              onPressed: () => context.push(Routes.signIn),
                              child: Text(l10n.authSignIn),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.exploreSubtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      SearchBar(
                        hintText: l10n.catalogSearchHint,
                        leading: const Icon(Icons.search_rounded),
                        textInputAction: TextInputAction.search,
                        onSubmitted: (q) => context.push(Routes.search, extra: CourseQuery(q: q)),
                      ),
                      const SizedBox(height: 16),
                      const _Banner(),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: _ContinueShelf()),
              if (categories case AsyncData(:final value) when value.data.isNotEmpty) ...[
                SliverToBoxAdapter(child: SectionHeader(title: l10n.exploreCategories)),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 44 * _textFactor(context),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: value.data.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final category = value.data[i];
                        return ActionChip(
                          label: Text(category.name),
                          onPressed: () => context.push(
                            Routes.search,
                            extra: CourseQuery(category: category.slug, categoryName: category.name),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: CachedView(
                  value: featured,
                  onRetry: () => ref.invalidate(featuredProvider),
                  builder: (context, cached) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (cached.refreshError != null) ...[const SizedBox(height: 16), OfflineNotice(cached: cached)],
                      _Shelf(title: l10n.catalogFeatured, courses: cached.data.featured, width: 280),
                      _Shelf(
                        title: l10n.catalogPopular,
                        courses: cached.data.popular,
                        query: const CourseQuery(sort: 'popular'),
                      ),
                      _Shelf(
                        title: l10n.catalogNew,
                        courses: cached.data.new2,
                        query: const CourseQuery(sort: 'newest'),
                      ),
                      _Shelf(
                        title: l10n.catalogFree,
                        courses: cached.data.free,
                        query: const CourseQuery(price: 'free'),
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The brand banner: the tagline and a way into the free courses (the audience-building lever).
class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final brand = theme.extension<BrandColors>()!;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Indigo.c800, Indigo.c950],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -24,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Amber.c300.withValues(alpha: 0.18)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.appTagline,
                  style: theme.textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(l10n.exploreBannerBody, style: theme.textTheme.bodySmall?.copyWith(color: Indigo.c100)),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: brand.accent,
                    foregroundColor: brand.onAccent,
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: () => context.push(Routes.search, extra: const CourseQuery(price: 'free')),
                  child: Text(l10n.exploreBannerCta),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Courses the student has started and not finished, most recent first, with their progress.
class _ContinueShelf extends ConsumerWidget {
  const _ContinueShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final started = [
      for (final mine in ref.watch(myCoursesProvider).value?.data ?? const <MyCourseResource>[])
        if (mine.completedAt == null) mine,
    ].take(6).toList();
    if (started.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.exploreContinue, onSeeAll: () => context.go(Routes.home)),
        SizedBox(
          height: 96 * _textFactor(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: started.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final mine = started[i];
              return SizedBox(
                width: 300,
                child: Card(
                  child: InkWell(
                    onTap: () => context.push(Routes.learn(mine.course.id)),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          NetImage(mine.course.coverUrl, width: 96, height: 54, radius: 8),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  mine.course.title ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 6),
                                LinearProgressIndicator(
                                  value: mine.progressPct / 100,
                                  semanticsLabel: l10n.learnProgress(mine.progressPct),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.play_circle_fill_rounded, size: 32, color: theme.colorScheme.primary),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({required this.title, required this.courses, this.query, this.width = 220});

  final String title;
  final List<CourseCardResource> courses;
  final CourseQuery? query;
  final double width;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: title,
          onSeeAll: query == null ? null : () => context.push(Routes.search, extra: query),
        ),
        SizedBox(
          // Cover + two-line title + professor + rating + price, growing with the phone's text size.
          height: width * 9 / 16 + 140 * _textFactor(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: courses.length,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: (context, i) => courseTile(context, courses[i], compact: true, width: width),
          ),
        ),
      ],
    );
  }
}

/// How much the phone's text setting enlarges body text: fixed-height rows grow by this. `scale(140)` would treat
/// 140 as a font size, which Android 14's nonlinear scaling barely enlarges.
double _textFactor(BuildContext context) => MediaQuery.textScalerOf(context).scale(14) / 14;

/// One card for any course list.
Widget courseTile(BuildContext context, CourseCardResource course, {bool compact = false, double width = 240}) {
  final l10n = AppLocalizations.of(context);
  return CourseTile(
    title: course.title ?? '',
    professor: course.professor.displayName,
    coverUrl: course.coverUrl,
    isFree: course.isFree,
    price: course.price == null ? null : (amountMinor: course.price!.amountMinor, currency: course.price!.currency),
    rating: course.rating,
    ratingCount: course.ratingCount,
    compact: compact,
    width: width,
    badges: [
      if (!compact) levelLabel(l10n, course.level),
      if (!compact && course.totalDurationSeconds > 0) durationLabel(l10n, course.totalDurationSeconds),
    ],
    onTap: () => context.push(Routes.course(course.slug)),
  );
}
