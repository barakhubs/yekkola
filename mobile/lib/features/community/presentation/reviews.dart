import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/i18n/formatters.dart';
import '../../../core/providers.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/api_error_text.dart';
import '../../catalog/presentation/widgets/catalog_widgets.dart';
import 'community_providers.dart';
import 'report_sheet.dart';

/// The course page's reviews (PRD-06 FR-12, PRD-04 FR-05): the score and the latest reviews with the
/// professor's replies. Hidden until the first review; readable offline once loaded.
class CourseReviewsSection extends ConsumerWidget {
  const CourseReviewsSection({
    super.key,
    required this.courseId,
    required this.slug,
    required this.rating,
    required this.count,
  });

  final String courseId;
  final String slug;
  final num? rating;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final reviews = ref.watch(courseReviewsProvider(slug)).value?.data.data ?? const <ReviewResource>[];
    // The course page's count may be an older copy: the reviews list decides too.
    if (count == 0 && reviews.isEmpty) return const SizedBox.shrink();
    final mineId = ref.watch(myReviewProvider(courseId)).value?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.reviewsTitle),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Rating(rating: rating, count: count, size: 18),
          ),
        ),
        for (final review in reviews) ReviewTile(review: review, mine: review.id == mineId),
      ],
    );
  }
}

class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review, this.mine = false});

  final ReviewResource review;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final when = DateTime.tryParse(review.createdAt);
    final name = (review.author.name ?? '').trim();
    final reply = review.reply;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.colorScheme.primaryContainer,
                foregroundColor: theme.colorScheme.onPrimaryContainer,
                child: ExcludeSemantics(child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase())),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? l10n.qaStudent : name,
                      style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Row(
                      children: [
                        _Stars(rating: review.rating),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            [
                              if (when != null) Formatters.date(when, locale),
                              if (review.editedAt != null) l10n.reviewEdited,
                            ].join(' · '),
                            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!mine) ReportMenu(target: ReportTarget.review, id: review.id),
            ],
          ),
          if ((review.body ?? '').isNotEmpty)
            Padding(padding: const EdgeInsets.fromLTRB(0, 8, 12, 0), child: Text(review.body!)),
          if (reply != null && (reply.body ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: BorderDirectional(start: BorderSide(color: theme.colorScheme.primary, width: 3)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.reviewTeacherReply,
                        style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(reply.body!, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating});

  final int rating;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).brightness == Brightness.dark ? Amber.c300 : Amber.c500;
    return Semantics(
      label: AppLocalizations.of(context).reviewStars(rating),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 16, color: color),
        ],
      ),
    );
  }
}

/// "Ton avis" in the course view: write, edit or delete my review. Whether I may (progress threshold, my own
/// course…) is the API's call; its refusal is shown as it explains it.
class MyReviewCard extends ConsumerWidget {
  const MyReviewCard({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final value = ref.watch(myReviewProvider(courseId));
    // Offline or failing: nothing to offer (a review is posted online).
    if (value is! AsyncData<ReviewResource?>) return const SizedBox.shrink();
    final mine = value.value;

    Future<void> edit() => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReviewSheet(courseId: courseId, existing: mine),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: mine == null
              ? Row(
                  children: [
                    Icon(Icons.rate_review_outlined, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(child: Text(l10n.reviewPrompt, style: theme.textTheme.bodySmall)),
                    TextButton(onPressed: edit, child: Text(l10n.reviewWrite)),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.reviewMine,
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        TextButton(onPressed: edit, child: Text(l10n.reviewEdit)),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ReviewTile(review: mine, mine: true),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class ReviewSheet extends ConsumerStatefulWidget {
  const ReviewSheet({super.key, required this.courseId, this.existing});

  final String courseId;
  final ReviewResource? existing;

  @override
  ConsumerState<ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<ReviewSheet> {
  late int _rating = widget.existing?.rating ?? 0;
  late final _body = TextEditingController(text: widget.existing?.body);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiException.guard(action);
      ref.read(reviewsChangedProvider.notifier).changed();
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on ApiException catch (e) {
      setState(() => _error = e.fieldError('rating') ?? e.fieldError('body') ?? apiErrorText(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() {
    final l10n = AppLocalizations.of(context);
    final api = ref.read(yekkolaApiProvider).review;
    final text = _body.text.trim();
    final body = ReviewRequest(rating: _rating, body: text.isEmpty ? null : text);
    return _run(
      () => widget.existing == null
          ? api.coursesReviewStore(course: widget.courseId, body: body)
          : api.coursesReviewUpdate(course: widget.courseId, body: body),
      l10n.reviewSaved,
    );
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.reviewDeleteTitle),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.reviewDelete)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _run(
      () => ref.read(yekkolaApiProvider).review.coursesReviewDestroy(course: widget.courseId),
      l10n.reviewDeleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final star = theme.brightness == Brightness.dark ? Amber.c300 : Amber.c500;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.existing == null ? l10n.reviewWrite : l10n.reviewMine, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(l10n.reviewRatingLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    iconSize: 40,
                    tooltip: l10n.reviewStars(i),
                    isSelected: i <= _rating,
                    icon: Icon(Icons.star_outline_rounded, color: star),
                    selectedIcon: Icon(Icons.star_rounded, color: star),
                    onPressed: _busy ? null : () => setState(() => _rating = i),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _body,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l10n.reviewBodyHint, alignLabelWithHint: true),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                ),
              ),
            FilledButton(onPressed: _rating == 0 || _busy ? null : _save, child: Text(l10n.reviewPublish)),
            if (widget.existing != null) ...[
              const SizedBox(height: 8),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                onPressed: _busy ? null : _delete,
                child: Text(l10n.reviewDelete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
