import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/i18n/formatters.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../catalog/presentation/widgets/catalog_widgets.dart';
import 'learning_providers.dart';

enum _Filter { all, inProgress, completed }

/// The "My courses" tab (PRD-06 FR-01): enrolled courses with progress and last activity, most recently active
/// first (the API's order), filterable by in progress / completed; readable offline once loaded.
class MyCoursesScreen extends ConsumerStatefulWidget {
  const MyCoursesScreen({super.key});

  @override
  ConsumerState<MyCoursesScreen> createState() => _MyCoursesScreenState();
}

class _MyCoursesScreenState extends ConsumerState<MyCoursesScreen> {
  _Filter _filter = _Filter.all;

  bool _matches(MyCourseResource mine) => switch (_filter) {
    _Filter.all => true,
    _Filter.inProgress => mine.completedAt == null,
    _Filter.completed => mine.completedAt != null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final courses = ref.watch(myCoursesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.homeTitle)),
      body: CachedView(
        value: courses,
        onRetry: () => ref.invalidate(myCoursesProvider),
        builder: (context, cached) {
          final shown = cached.data.where(_matches).toList();
          return RefreshIndicator(
            onRefresh: () {
              ref.read(learningRefreshProvider.notifier).pull();
              return ref.read(myCoursesProvider.future).then((_) {}, onError: (_) {});
            },
            child: ListView(
              children: [
                OfflineNotice(cached: cached),
                if (cached.data.isEmpty)
                  EmptyState(
                    icon: Icons.play_lesson_outlined,
                    title: l10n.learnNoCourses,
                    action: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
                      onPressed: () => context.go(Routes.explore),
                      child: Text(l10n.learnExplore),
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final (filter, label) in [
                          (_Filter.all, l10n.learnFilterAll),
                          (_Filter.inProgress, l10n.learnFilterInProgress),
                          (_Filter.completed, l10n.learnFilterCompleted),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: _filter == filter,
                            onSelected: (_) => setState(() => _filter = filter),
                          ),
                      ],
                    ),
                  ),
                  if (shown.isEmpty) EmptyState(icon: Icons.filter_list_rounded, title: l10n.learnNoneInFilter),
                  for (final mine in shown) _CourseRow(mine: mine),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.mine});

  final MyCourseResource mine;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final lastActivity = DateTime.tryParse(mine.lastActivityAt ?? '');

    final done = mine.completedAt != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Card(
        child: InkWell(
          onTap: () => context.push(Routes.learn(mine.course.id)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                NetImage(mine.course.coverUrl, width: 112, height: 63, radius: 8),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mine.course.title ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        mine.course.professor.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: mine.progressPct / 100,
                        semanticsLabel: l10n.learnProgress(mine.progressPct),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (done) ...[
                            Icon(Icons.emoji_events_rounded, size: 16, color: theme.colorScheme.primary),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              [
                                done ? l10n.learnCompleted : l10n.learnProgress(mine.progressPct),
                                if (lastActivity != null) l10n.learnLastActivity(Formatters.date(lastActivity, locale)),
                              ].join(' · '),
                              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
