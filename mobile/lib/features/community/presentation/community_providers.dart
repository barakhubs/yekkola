import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/cache/response_cache.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../data/qa_repository.dart';

/// Bumped after a post is sent or on pull to refresh: the Q&A copies are fetched again within 30 s.
class QaRefresh extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void pull() => state = DateTime.now();
}

final qaRefreshProvider = NotifierProvider<QaRefresh, DateTime?>(QaRefresh.new);

bool _recently(DateTime? at) => at != null && DateTime.now().difference(at) < const Duration(seconds: 30);

String? _userId(Ref ref) => switch (ref.watch(authControllerProvider)) {
  SignedIn(:final user) => user.id,
  SignedOut() => null,
};

/// Questions on a lesson (PRD-06 FR-13), most recently active first; kept on the phone (readable offline).
final lessonThreadsProvider = StreamProvider.autoDispose.family<Cached<List<ThreadResource>>, String>((ref, lessonUid) {
  final userId = _userId(ref);
  if (userId == null) return const Stream.empty();
  final api = ref.watch(yekkolaApiProvider);
  return ref
      .watch(responseCacheProvider)
      .watch(
        'user:$userId:threads:$lessonUid',
        force: _recently(ref.watch(qaRefreshProvider)),
        fetch: () async =>
            (await ApiException.guard(() => api.thread.lessonsThreadsIndex(lesson: lessonUid, perPage: 50))).toJson(),
        parse: (json) => LessonsThreadsIndexResponse200.fromJson(json).data,
      );
}, retry: (_, _) => null);

/// One question with its replies; kept on the phone.
final threadProvider = StreamProvider.autoDispose.family<Cached<ThreadResource>, String>((ref, threadId) {
  final userId = _userId(ref);
  if (userId == null) return const Stream.empty();
  final api = ref.watch(yekkolaApiProvider);
  return ref
      .watch(responseCacheProvider)
      .watch(
        'user:$userId:thread:$threadId',
        force: _recently(ref.watch(qaRefreshProvider)),
        fetch: () async => (await ApiException.guard(() => api.thread.threadsShow(thread: threadId))).toJson(),
        parse: (json) => ThreadsShowResponse200.fromJson(json).data,
      );
}, retry: (_, _) => null);

final pendingQuestionsProvider = StreamProvider.autoDispose.family<List<PendingPost>, String>((ref, lessonUid) {
  final userId = _userId(ref);
  if (userId == null) return Stream.value(const []);
  return ref.watch(qaRepositoryProvider).pendingQuestions(userId, lessonUid);
});

final pendingRepliesProvider = StreamProvider.autoDispose.family<List<PendingPost>, String>((ref, threadId) {
  final userId = _userId(ref);
  if (userId == null) return Stream.value(const []);
  return ref.watch(qaRepositoryProvider).pendingReplies(userId, threadId);
});

/// Questions and replies of a lesson the API refused.
final refusedPostsProvider = StreamProvider.autoDispose.family<List<RefusedPost>, String>((ref, lessonUid) {
  final userId = _userId(ref);
  if (userId == null) return Stream.value(const []);
  return ref.watch(qaRepositoryProvider).refused(userId, lessonUid);
});

/// Published reviews of a course (PRD-06 FR-12), newest first: the first page, kept on the phone.
final courseReviewsProvider = StreamProvider.autoDispose.family<Cached<CoursesReviewsIndexResponse200>, String>((
  ref,
  slug,
) {
  final lang = ref.watch(localeControllerProvider).languageCode;
  final api = ref.watch(yekkolaApiProvider);
  return ref
      .watch(responseCacheProvider)
      .watch(
        '$lang:reviews:$slug',
        force: _recently(ref.watch(reviewsChangedProvider)),
        fetch: () async =>
            (await ApiException.guard(() => api.review.coursesReviewsIndex(slug: slug, perPage: 10))).toJson(),
        parse: CoursesReviewsIndexResponse200.fromJson,
      );
}, retry: (_, _) => null);

/// Bumped when my review changes, so the course's reviews and my review are fetched again.
class ReviewsChanged extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void changed() => state = DateTime.now();
}

final reviewsChangedProvider = NotifierProvider<ReviewsChanged, DateTime?>(ReviewsChanged.new);

/// My review of a course, or null if I haven't written one. Online only (it is short-lived state).
final myReviewProvider = FutureProvider.autoDispose.family<ReviewResource?, String>((ref, courseId) async {
  ref.watch(reviewsChangedProvider);
  if (_userId(ref) == null) return null;
  final api = ref.watch(yekkolaApiProvider);
  try {
    return (await ApiException.guard(() => api.review.coursesReviewShow(course: courseId))).data;
  } on ApiException catch (e) {
    if (e.status == 404) return null;
    rethrow;
  }
}, retry: (_, _) => null);
