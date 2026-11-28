import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/i18n/formatters.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../checkout/presentation/course_action_bar.dart';
import '../../community/presentation/reviews.dart';
import 'catalog_labels.dart';
import 'catalog_providers.dart';
import 'widgets/catalog_widgets.dart';

/// A course page (PRD-04 FR-04): what it teaches, who teaches it, the curriculum with download sizes (data
/// cost matters — PRD-07 FR-08), the price and the enrol/buy action. Readable offline once opened.
class CourseScreen extends ConsumerWidget {
  const CourseScreen({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(courseProvider(slug));

    return Scaffold(
      appBar: AppBar(backgroundColor: _Header.background, foregroundColor: Colors.white, scrolledUnderElevation: 0),
      bottomNavigationBar: switch (value) {
        AsyncData(:final value) => CourseActionBar(course: value.data),
        _ => null,
      },
      body: CachedView(
        value: value,
        onRetry: () => ref.invalidate(courseProvider(slug)),
        builder: (context, cached) => RefreshIndicator(
          onRefresh: () {
            ref.read(catalogRefreshProvider.notifier).pull();
            return ref.read(courseProvider(slug).future).then((_) {}, onError: (_) {});
          },
          child: _CourseBody(
            course: cached.data,
            notice: OfflineNotice(cached: cached),
          ),
        ),
      ),
    );
  }
}

class _CourseBody extends StatelessWidget {
  const _CourseBody({required this.course, required this.notice});

  final CourseDetailResource course;
  final Widget notice;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;

    return ListView(
      children: [
        notice,
        _Header(course: course),
        if (course.outcomes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.courseOutcomes, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    for (final outcome in course.outcomes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.check_rounded, size: 20, color: theme.colorScheme.primary),
                            const SizedBox(width: 12),
                            Expanded(child: Text(outcome, style: theme.textTheme.bodySmall)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        SectionHeader(title: l10n.courseIncludes),
        _Includes(
          items: [
            (Icons.menu_book_outlined, l10n.courseLessons(course.lessonCount)),
            if (course.totalDurationSeconds > 0)
              (Icons.schedule_outlined, durationLabel(l10n, course.totalDurationSeconds)),
            if (course.downloadBytes > 0) ...[
              (Icons.download_for_offline_outlined, l10n.courseIncludesOffline),
              (Icons.sd_storage_outlined, l10n.courseDownloadSize(Formatters.bytes(course.downloadBytes, locale))),
            ],
            (Icons.translate, course.language == 'en' ? l10n.courseLanguageEn : l10n.courseLanguageFr),
            (Icons.signal_cellular_alt_rounded, levelLabel(l10n, course.level)),
          ],
        ),
        SectionHeader(
          title: l10n.courseCurriculum,
          subtitle: [
            l10n.courseSections(course.sections.length),
            l10n.courseLessons(course.lessonCount),
            if (course.totalDurationSeconds > 0) durationLabel(l10n, course.totalDurationSeconds),
          ].join(' · '),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Card(
            child: Column(
              children: [
                for (var i = 0; i < course.sections.length; i++) ...[
                  if (i > 0) const Divider(),
                  _SectionTile(section: course.sections[i], expanded: course.sections.length <= 2),
                ],
              ],
            ),
          ),
        ),
        if (course.requirements.isNotEmpty) ...[
          SectionHeader(title: l10n.courseRequirements),
          for (final requirement in course.requirements)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(padding: EdgeInsets.only(top: 9), child: Icon(Icons.circle, size: 6)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(requirement)),
                ],
              ),
            ),
        ],
        if ((course.description ?? '').isNotEmpty) ...[
          SectionHeader(title: l10n.courseAbout),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _ExpandableText(course.description!)),
        ],
        CourseReviewsSection(courseId: course.id, slug: course.slug, rating: course.rating, count: course.ratingCount),
        SectionHeader(title: l10n.courseTeacher),
        _TeacherCard(professor: course.professor),
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Title, subtitle, rating, students, teacher and price on a dark band under the cover.
class _Header extends StatelessWidget {
  const _Header({required this.course});

  final CourseDetailResource course;

  static const background = Slate.c900;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final width = MediaQuery.sizeOf(context).width;
    const muted = Slate.c300;
    final updated = DateTime.tryParse(course.updatedAt ?? '');

    return ColoredBox(
      color: background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NetImage(course.coverUrl, width: width - 32, height: (width - 32) * 9 / 16, radius: 12),
            const SizedBox(height: 16),
            Text(
              course.title ?? '',
              style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
            ),
            if (course.subtitle != null) ...[
              const SizedBox(height: 6),
              Text(course.subtitle!, style: theme.textTheme.bodyMedium?.copyWith(color: Slate.c200)),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Rating(rating: course.rating, count: course.ratingCount, onDark: true),
                if (course.enrollmentCount > 0)
                  Text(
                    l10n.courseStudents(course.enrollmentCount),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => context.push(Routes.professor(course.professor.slug)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 1,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: l10n.courseBy(course.professor.displayName)),
                        if (course.professor.isVerified)
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: Indigo.c300,
                                semanticLabel: l10n.professorVerified,
                              ),
                            ),
                          ),
                      ],
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Indigo.c200,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: Indigo.c200,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                if (updated != null)
                  _Meta(icon: Icons.update, text: l10n.courseUpdatedOn(Formatters.date(updated, locale))),
                _Meta(
                  icon: Icons.translate,
                  text: course.language == 'en' ? l10n.courseLanguageEn : l10n.courseLanguageFr,
                ),
                for (final audience in course.audience)
                  _Meta(icon: Icons.school_outlined, text: audienceLabel(l10n, audience)),
              ],
            ),
            const SizedBox(height: 16),
            PriceTag(
              isFree: course.isFree,
              amountMinor: course.price?.amountMinor,
              currency: course.price?.currency,
              large: true,
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: Slate.c300),
      const SizedBox(width: 4),
      Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Slate.c300)),
    ],
  );
}

class _Includes extends StatelessWidget {
  const _Includes({required this.items});

  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        for (final (icon, text) in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(child: Text(text)),
              ],
            ),
          ),
      ],
    ),
  );
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({required this.section, required this.expanded});

  final CourseDetailResourceSectionsItem section;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;

    return ExpansionTile(
      initiallyExpanded: expanded,
      title: Text(section.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
      subtitle: Text(l10n.courseLessons(section.lessons.length), style: theme.textTheme.bodySmall),
      childrenPadding: const EdgeInsets.only(bottom: 8),
      children: [
        for (final lesson in section.lessons)
          ListTile(
            dense: true,
            leading: Icon(lessonIcon(lesson.type2), semanticLabel: lessonTypeLabel(l10n, lesson.type2)),
            title: Text(lesson.title, style: theme.textTheme.bodyMedium),
            subtitle: switch ([
              if (lesson.durationSeconds != null) durationLabel(l10n, lesson.durationSeconds!),
              if (lesson.downloadBytes > 0) Formatters.bytes(lesson.downloadBytes, locale),
            ]) {
              final parts when parts.isNotEmpty => Text(parts.join(' · ')),
              _ => null,
            },
            trailing: lesson.isPreview ? Pill(label: l10n.coursePreview, tone: PillTone.primary) : null,
          ),
      ],
    );
  }
}

/// Long text folded to a few lines with "Afficher plus".
class _ExpandableText extends StatefulWidget {
  const _ExpandableText(this.text);

  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final long = widget.text.length > 280;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.text, maxLines: _open || !long ? null : 5, overflow: _open || !long ? null : TextOverflow.fade),
        if (long)
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => setState(() => _open = !_open),
            child: Text(_open ? l10n.courseShowLess : l10n.courseShowMore),
          ),
      ],
    );
  }
}

class _TeacherCard extends StatelessWidget {
  const _TeacherCard({required this.professor});

  final PublicProfessorResource professor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: InkWell(
          onTap: () => context.push(Routes.professor(professor.slug)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                NetImage(professor.avatarUrl, width: 64, height: 64, radius: 32, icon: Icons.person_outline),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              professor.displayName,
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (professor.isVerified) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.verified_rounded,
                              size: 18,
                              color: theme.colorScheme.primary,
                              semanticLabel: l10n.professorVerified,
                            ),
                          ],
                        ],
                      ),
                      if (professor.headline != null)
                        Text(
                          professor.headline!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Rating(rating: professor.rating, count: professor.ratingCount),
                          if (professor.studentCount > 0)
                            Text(l10n.courseStudents(professor.studentCount), style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
