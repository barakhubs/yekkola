import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/api_error_text.dart';
import '../../catalog/presentation/catalog_labels.dart';
import '../../catalog/presentation/widgets/catalog_widgets.dart';
import '../../community/presentation/reviews.dart';
import '../../media/data/hls_downloader.dart';
import '../../media/presentation/download_options.dart';
import '../../media/presentation/downloads_controller.dart';
import '../../../core/sync/sync_providers.dart';
import 'certificates_screen.dart';
import 'learning_providers.dart';
import 'document_screen.dart';
import 'lesson_player_screen.dart';
import 'quiz_screen.dart';

/// A course as its student sees it (PRD-06 FR-02): progress, "continue", and the curriculum with each
/// lesson's status. Video and audio lessons play online or, once downloaded, offline (PRD-07 FR-16);
/// downloads start here. Readable offline once opened.
class LearnCourseScreen extends ConsumerWidget {
  const LearnCourseScreen({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final value = ref.watch(learnCourseProvider(courseId));

    return Scaffold(
      appBar: AppBar(title: Text(value.value?.data.course.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: CachedView(
        value: value,
        onRetry: () => ref.invalidate(learnCourseProvider(courseId)),
        builder: (context, cached) {
          final view = cached.data;
          final lessons = [for (final s in view.sections) ...s.lessons];
          LearningViewResourceSectionsItemLessonsItem? continueWith;
          for (final lesson in lessons) {
            if (lesson.uid == view.continueLessonUid) continueWith = lesson;
          }

          return RefreshIndicator(
            onRefresh: () {
              ref.read(learningRefreshProvider.notifier).pull();
              return ref.read(learnCourseProvider(courseId).future).then((_) {}, onError: (_) {});
            },
            child: ListView(
              children: [
                OfflineNotice(cached: cached),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              NetImage(view.course.coverUrl, width: 96, height: 54, radius: 8),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      view.course.title ?? '',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                                    ),
                                    Text(
                                      view.course.professor.displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          LinearProgressIndicator(
                            value: view.progressPct / 100,
                            minHeight: 8,
                            semanticsLabel: l10n.learnProgress(view.progressPct),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            [
                              view.completedAt != null ? l10n.learnCompleted : l10n.learnProgress(view.progressPct),
                              l10n.learnLessonsDone(
                                lessons.where((l) => l.status == 'completed').length,
                                lessons.length,
                              ),
                            ].join(' · '),
                            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                          if (continueWith != null) ...[
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              icon: const Icon(Icons.play_arrow_rounded),
                              onPressed: () => openLesson(context, ref, courseId, continueWith!),
                              label: Text(
                                l10n.learnContinue(continueWith.title),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                if (view.completedAt != null) _Finished(courseId: courseId),
                MyReviewCard(courseId: courseId),
                for (final (index, section) in view.sections.indexed) ...[
                  SectionHeader(
                    title: section.title,
                    subtitle: l10n.courseLessons(section.lessons.length),
                    padding: EdgeInsets.fromLTRB(16, index == 0 ? 16 : 24, 16, 8),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Card(
                      child: Column(
                        children: [
                          for (final (i, lesson) in section.lessons.indexed) ...[
                            if (i > 0) const Divider(indent: 56),
                            _LessonRow(courseId: courseId, lesson: lesson),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

bool _playable(String type) => type == 'video' || type == 'audio';

/// Plays a video/audio lesson: the download if this account has a complete one, else streaming. Documents and
/// quizzes come in a later step.
Future<void> openLesson(
  BuildContext context,
  WidgetRef ref,
  String courseId,
  LearningViewResourceSectionsItemLessonsItem lesson,
) async {
  if (lesson.type2 == 'document') {
    await context.push(
      Routes.document(courseId, lesson.uid),
      extra: DocumentArgs(title: lesson.title, completed: lesson.status == 'completed'),
    );
  } else if (lesson.type2 == 'quiz') {
    await context.push(
      Routes.quiz(courseId, lesson.uid),
      extra: QuizArgs(title: lesson.title, facts: lesson.quiz),
    );
  } else if (!_playable(lesson.type2)) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).learnSoon)));
    return;
  } else {
    await _play(context, ref, courseId, lesson);
  }
  // Back from the lesson: send the progress, then show the updated statuses and "continue".
  if (!context.mounted) return;
  final engine = ref.read(syncEngineProvider);
  final refresh = ref.read(learningRefreshProvider.notifier);
  await engine.flush();
  refresh.pull();
}

Future<void> _play(
  BuildContext context,
  WidgetRef ref,
  String courseId,
  LearningViewResourceSectionsItemLessonsItem lesson,
) async {
  final download = ref.read(downloadsControllerProvider)[lesson.uid]?.download;
  // A complete download still within its license plays offline; an expired one streams instead (online).
  if (download != null && download.isComplete && download.isUsableAt(DateTime.now().toUtc())) {
    await context.push(Routes.offlinePlayer(lesson.uid), extra: lesson.title);
  } else {
    await context.push(
      Routes.lesson(courseId, lesson.uid),
      extra: LessonArgs(title: lesson.title, positionSeconds: lesson.positionSeconds),
    );
  }
}

class _LessonRow extends ConsumerWidget {
  const _LessonRow({required this.courseId, required this.lesson});

  final String courseId;
  final LearningViewResourceSectionsItemLessonsItem lesson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final entry = ref.watch(downloadsControllerProvider.select((s) => s[lesson.uid]));
    final download = entry?.download;
    final controller = ref.read(downloadsControllerProvider.notifier);

    final status = switch (lesson.status) {
      'completed' => Icon(
        Icons.check_circle,
        color: Theme.of(context).colorScheme.primary,
        semanticLabel: l10n.learnLessonDone,
      ),
      'in_progress' => Icon(Icons.timelapse, semanticLabel: l10n.learnLessonStarted),
      _ => Icon(lessonIcon(lesson.type2), semanticLabel: lessonTypeLabel(l10n, lesson.type2)),
    };

    final details = [
      lessonTypeLabel(l10n, lesson.type2),
      if (lesson.durationSeconds != null) durationLabel(l10n, lesson.durationSeconds!),
      switch (entry?.phase) {
        DownloadPhase.downloading => l10n.mediaDownloading((entry!.progress * 100).round()),
        DownloadPhase.queued => l10n.downloadQueued,
        DownloadPhase.waitingForWifi => l10n.downloadWaitingForWifi,
        DownloadPhase.waitingForNetwork => l10n.downloadWaitingForNetwork,
        DownloadPhase.failed when entry?.error != null => apiErrorText(l10n, entry!.error!),
        _ when download != null && download.isComplete => l10n.learnDownloaded,
        _ => null,
      },
    ].whereType<String>().join(' · ');

    Widget? trailing;
    if (_playable(lesson.type2)) {
      if (const {
        DownloadPhase.downloading,
        DownloadPhase.queued,
        DownloadPhase.waitingForWifi,
        DownloadPhase.waitingForNetwork,
      }.contains(entry?.phase)) {
        trailing = IconButton(
          tooltip: l10n.mediaPause,
          icon: const Icon(Icons.pause),
          onPressed: () => controller.pause(lesson.uid),
        );
      } else if (download != null && download.isComplete) {
        trailing = IconButton(
          tooltip: l10n.mediaDelete,
          icon: const Icon(Icons.download_done),
          onPressed: () => controller.delete(lesson.uid),
        );
      } else {
        trailing = IconButton(
          tooltip: l10n.mediaDownload,
          icon: const Icon(Icons.download_outlined),
          onPressed: () async {
            // The size is always shown before anything is downloaded; our lowest is the default (PRD-07 FR-08).
            var options = DownloadOption.listFrom(lesson.downloads);
            if (options.isEmpty) {
              // An older saved copy of the course without sizes: ask the API again.
              ref.read(learningRefreshProvider.notifier).pull();
              final fresh = await ref
                  .read(learnCourseProvider(courseId).future)
                  .then<LearningViewResource?>((c) => c.data, onError: (Object _) => null);
              final again = fresh == null
                  ? null
                  : [for (final s in fresh.sections) ...s.lessons].where((l) => l.uid == lesson.uid).firstOrNull;
              options = again == null ? const [] : DownloadOption.listFrom(again.downloads);
            }
            if (!context.mounted) return;
            if (options.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.downloadSizeUnavailable)));
              return;
            }
            final rendition = await chooseDownloadQuality(context, options, wifiOnly: ref.read(wifiOnlyProvider));
            if (rendition == null) return;
            final view = ref.read(learnCourseProvider(courseId)).value?.data;
            controller.enqueue(
              lesson.uid,
              rendition: rendition,
              labels: DownloadLabels(courseId: courseId, courseTitle: view?.course.title, lessonTitle: lesson.title),
            );
          },
        );
      }
    }

    return ListTile(
      leading: status,
      title: Text(lesson.title),
      subtitle: Text(details),
      trailing: trailing,
      onTap: () => openLesson(context, ref, courseId, lesson),
    );
  }
}

/// The finished-course moment (PRD-06 FR-16): congratulations, the certificate once issued, and the review
/// prompt just below.
class _Finished extends ConsumerWidget {
  const _Finished({required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final brand = theme.extension<BrandColors>()!;
    final certificate = ref.watch(courseCertificateProvider(courseId));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(color: brand.accent, borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.emoji_events_rounded, color: brand.onAccent, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.learnCongrats,
                      style: theme.textTheme.titleMedium?.copyWith(color: brand.onAccent, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(l10n.learnCongratsBody, style: theme.textTheme.bodySmall?.copyWith(color: brand.onAccent)),
              if (certificate != null) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                  icon: const Icon(Icons.workspace_premium_rounded),
                  label: Text(l10n.certificateView),
                  onPressed: () => context.push(Routes.certificate(certificate.id), extra: certificate),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
