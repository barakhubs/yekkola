import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/i18n/formatters.dart';
import '../../../core/router/app_router.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/presentation/widgets/catalog_widgets.dart';
import '../data/qa_repository.dart';
import 'community_providers.dart';
import 'report_sheet.dart';

/// When a queued post leaves the outbox (sent or refused), fetch the Q&A again so it shows as the API has it.
void _refreshWhenSent(WidgetRef ref, AsyncValue<List<PendingPost>>? previous, AsyncValue<List<PendingPost>> next) {
  final before = previous?.value?.length ?? 0;
  if ((next.value?.length ?? 0) < before) ref.read(qaRefreshProvider.notifier).pull();
}

void _sendNow(WidgetRef ref) => unawaited(ref.read(syncEngineProvider).flush());

String? _userId(WidgetRef ref) => switch (ref.read(authControllerProvider)) {
  SignedIn(:final user) => user.id,
  SignedOut() => null,
};

/// Questions on a lesson (PRD-06 FR-13, §6): readable offline from the phone's copy; a new question is queued
/// and sent when online, shown meanwhile as waiting.
class LessonQuestionsScreen extends ConsumerWidget {
  const LessonQuestionsScreen({super.key, required this.lessonUid, this.lessonTitle});

  final String lessonUid;
  final String? lessonTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final threads = ref.watch(lessonThreadsProvider(lessonUid));
    final pending = ref.watch(pendingQuestionsProvider(lessonUid)).value ?? const [];
    final refused = ref.watch(refusedPostsProvider(lessonUid)).value ?? const [];
    ref.listen(pendingQuestionsProvider(lessonUid), (previous, next) => _refreshWhenSent(ref, previous, next));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.qaTitle),
            if (lessonTitle != null)
              Text(
                lessonTitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w400),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add_comment_outlined),
        label: Text(l10n.qaAsk),
        onPressed: () => _ask(context, ref),
      ),
      body: Column(
        children: [
          // Above the list, so they show even when the list can't be loaded (offline, lesson gone).
          if (refused.isNotEmpty || pending.isNotEmpty)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(top: 6),
                children: [
                  for (final post in refused) _RefusedCard(post: post, onDismiss: () => _dismiss(ref, lessonUid, post)),
                  for (final post in pending) _PendingCard(post: post),
                ],
              ),
            ),
          Expanded(
            child: CachedView(
              value: threads,
              onRetry: () => ref.invalidate(lessonThreadsProvider(lessonUid)),
              builder: (context, cached) => RefreshIndicator(
                onRefresh: () {
                  ref.read(qaRefreshProvider.notifier).pull();
                  _sendNow(ref);
                  return ref.read(lessonThreadsProvider(lessonUid).future).then((_) {}, onError: (_) {});
                },
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    OfflineNotice(cached: cached),
                    if (cached.data.isEmpty && pending.isEmpty)
                      EmptyState(icon: Icons.forum_outlined, title: l10n.qaEmpty)
                    else
                      for (final thread in cached.data) _ThreadTile(thread: thread),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _ask(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AskSheet(),
    );
    final userId = _userId(ref);
    if (result == null || userId == null) return;
    await ref.read(qaRepositoryProvider).ask(userId, lessonUid, title: result.$1, body: result.$2);
    _sendNow(ref);
  }
}

Future<void> _dismiss(WidgetRef ref, String lessonUid, RefusedPost post) async {
  final userId = _userId(ref);
  if (userId != null) await ref.read(qaRepositoryProvider).dismissRefused(userId, lessonUid, post.localId);
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({required this.thread});

  final ThreadResource thread;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final replies = thread.replyCount.asInteger ?? thread.replyCount.asInteger2 ?? 0;
    final answered = thread.status == 'answered';
    final when = DateTime.tryParse(thread.lastReplyAt ?? thread.createdAt);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Card(
        child: InkWell(
          onTap: () => context.push(Routes.thread(thread.id)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(thread.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  thread.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Pill(
                      label: answered ? l10n.qaAnswered : l10n.qaOpen,
                      tone: answered ? PillTone.primary : PillTone.neutral,
                      icon: answered ? Icons.check_circle_outline : Icons.schedule,
                    ),
                    Text(l10n.qaReplies(replies), style: theme.textTheme.labelSmall),
                    Text(
                      [
                        _authorName(l10n, thread.author.name, isMe: thread.author.isMe),
                        if (when != null) Formatters.date(when, locale),
                      ].join(' · '),
                      style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _authorName(AppLocalizations l10n, String? name, {required bool isMe}) =>
    isMe ? l10n.qaYou : ((name ?? '').trim().isEmpty ? l10n.qaStudent : name!);

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.post});

  final PendingPost post;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Card(
        color: theme.colorScheme.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (post.title != null)
                Text(post.title!, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(post.body, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    Icon(Icons.cloud_upload_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${l10n.qaPending} · ${l10n.qaPendingNote}',
                        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RefusedCard extends StatelessWidget {
  const _RefusedCard({required this.post, required this.onDismiss});

  final RefusedPost post;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.colorScheme.error),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 4, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          l10n.qaRefused(post.message ?? l10n.errorGeneric),
                          style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.error),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (post.title != null)
                        Text(post.title!, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                      SelectableText(post.body, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
              IconButton(tooltip: l10n.commonClear, icon: const Icon(Icons.close), onPressed: onDismiss),
            ],
          ),
        ),
      ),
    );
  }
}

class _AskSheet extends StatefulWidget {
  const _AskSheet();

  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String? required(String? v) => (v ?? '').trim().isEmpty ? l10n.qaRequired : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.qaAsk, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              autofocus: true,
              maxLength: 200,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l10n.qaQuestionTitle),
              validator: required,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _body,
              minLines: 4,
              maxLines: 8,
              maxLength: 5000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l10n.qaQuestionBody, alignLabelWithHint: true),
              validator: required,
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                if (_form.currentState!.validate()) Navigator.pop(context, (_title.text.trim(), _body.text.trim()));
              },
              child: Text(l10n.qaSend),
            ),
          ],
        ),
      ),
    );
  }
}

/// One question and its replies; the professor's replies are highlighted. A reply is queued like a question.
class ThreadScreen extends ConsumerStatefulWidget {
  const ThreadScreen({super.key, required this.threadId});

  final String threadId;

  @override
  ConsumerState<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends ConsumerState<ThreadScreen> {
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send(String lessonUid) async {
    final body = _reply.text.trim();
    final userId = _userId(ref);
    if (body.isEmpty || userId == null) return;
    await ref.read(qaRepositoryProvider).reply(userId, widget.threadId, lessonUid: lessonUid, body: body);
    _reply.clear();
    _sendNow(ref);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final value = ref.watch(threadProvider(widget.threadId));
    final pending = ref.watch(pendingRepliesProvider(widget.threadId)).value ?? const [];

    ref.listen(pendingRepliesProvider(widget.threadId), (previous, next) => _refreshWhenSent(ref, previous, next));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.qaTitle)),
      body: CachedView(
        value: value,
        onRetry: () => ref.invalidate(threadProvider(widget.threadId)),
        builder: (context, cached) {
          final thread = cached.data;
          final created = DateTime.tryParse(thread.createdAt);
          final refused = [
            for (final post in ref.watch(refusedPostsProvider(thread.lessonUid)).value ?? const <RefusedPost>[])
              if (post.threadId == widget.threadId) post,
          ];
          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () {
                    ref.read(qaRefreshProvider.notifier).pull();
                    _sendNow(ref);
                    return ref.read(threadProvider(widget.threadId).future).then((_) {}, onError: (_) {});
                  },
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 16),
                    children: [
                      OfflineNotice(cached: cached),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                thread.title,
                                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (!thread.author.isMe) ReportMenu(target: ReportTarget.thread, id: thread.id),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        child: Text(
                          [
                            _authorName(l10n, thread.author.name, isMe: thread.author.isMe),
                            if (created != null) Formatters.date(created, locale),
                            if (thread.lessonTitle != null) thread.lessonTitle!,
                          ].join(' · '),
                          style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: SelectableText(thread.body)),
                      const Divider(height: 24),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Text(
                          l10n.qaReplies(thread.replies?.length ?? 0),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      for (final reply in thread.replies ?? const <ThreadResourceRepliesItem>[])
                        _ReplyBubble(reply: reply),
                      for (final post in refused)
                        _RefusedCard(post: post, onDismiss: () => _dismiss(ref, thread.lessonUid, post)),
                      for (final post in pending) _PendingCard(post: post),
                    ],
                  ),
                ),
              ),
              _ReplyBar(controller: _reply, onSend: () => _send(thread.lessonUid)),
            ],
          );
        },
      ),
    );
  }
}

class _ReplyBubble extends StatelessWidget {
  const _ReplyBubble({required this.reply});

  final ThreadResourceRepliesItem reply;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final teacher = reply.author.isProfessor;
    final when = DateTime.tryParse(reply.createdAt);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: teacher ? theme.colorScheme.primaryContainer : theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _authorName(l10n, reply.author.name, isMe: reply.author.isMe),
                          style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (teacher) Pill(label: l10n.qaTeacher, tone: PillTone.accent, icon: Icons.school_outlined),
                        if (when != null)
                          Text(
                            Formatters.date(when, locale),
                            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  if (!reply.author.isMe) ReportMenu(target: ReportTarget.reply, id: reply.id),
                ],
              ),
              Padding(padding: const EdgeInsets.only(right: 10), child: SelectableText(reply.body)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplyBar extends StatelessWidget {
  const _ReplyBar({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 5000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: l10n.qaReplyHint, counterText: '', isDense: true),
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filled(tooltip: l10n.qaSend, icon: const Icon(Icons.send_rounded), onPressed: onSend),
            ],
          ),
        ),
      ),
    );
  }
}
