import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/db/app_database.dart';
import '../../../core/sync/outbox.dart';
import '../../../core/sync/sync_engine.dart';

/// A question or reply written on the phone and not yet accepted by the API.
class PendingPost {
  const PendingPost({required this.localId, required this.body, required this.createdAt, this.title});

  final String localId;
  final String? title;
  final String body;
  final DateTime createdAt;
}

/// A question or reply the API refused for good (access ended, thread hidden, invalid): kept so the student
/// gets their text back with the reason instead of losing it silently.
class RefusedPost {
  const RefusedPost({
    required this.localId,
    required this.body,
    required this.code,
    this.title,
    this.message,
    this.threadId,
  });

  factory RefusedPost.fromJson(Map<String, Object?> json) => RefusedPost(
    localId: json['local_id']! as String,
    title: json['title'] as String?,
    body: json['body']! as String,
    code: json['code']! as String,
    message: json['message'] as String?,
    threadId: json['thread_id'] as String?,
  );

  final String localId;
  final String? title;
  final String body;
  final String code;

  /// The API's translated explanation, when it gave one.
  final String? message;

  /// Set for a reply (null for a question).
  final String? threadId;

  Map<String, Object?> toJson() => {
    'local_id': localId,
    'title': title,
    'body': body,
    'code': code,
    'message': message,
    'thread_id': threadId,
  };
}

/// Lesson Q&A writes (PRD-06 FR-13, §6 "postable when back online"): questions and replies go to the outbox
/// and are sent by the sync engine, so they can be written offline. Reading is the [ResponseCache]'s job.
class QaRepository {
  QaRepository(this._db, this._outbox, {Random? random}) : _random = random ?? Random.secure();

  final AppDatabase _db;
  final OutboxStore _outbox;
  final Random _random;

  static const threadKind = 'qa_thread';
  static const replyKind = 'qa_reply';

  /// Refused questions and replies are kept per lesson, so a reply refused because its thread is gone still
  /// shows on the lesson's list.
  static String refusedKey(String userId, String lessonUid) => 'qa_refused:$userId:$lessonUid';

  String _localId() => '${DateTime.now().toUtc().microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}';

  Future<void> ask(String userId, String lessonUid, {required String title, required String body}) {
    final id = _localId();
    return _outbox.put(
      userId: userId,
      kind: threadKind,
      key: id,
      payload: {
        'local_id': id,
        'lesson_uid': lessonUid,
        'title': title,
        'body': body,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      merge: (_, next) => next,
    );
  }

  Future<void> reply(String userId, String threadId, {required String lessonUid, required String body}) {
    final id = _localId();
    return _outbox.put(
      userId: userId,
      kind: replyKind,
      key: id,
      payload: {
        'local_id': id,
        'thread_id': threadId,
        'lesson_uid': lessonUid,
        'body': body,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      merge: (_, next) => next,
    );
  }

  /// Questions on [lessonUid] still waiting to be sent.
  Stream<List<PendingPost>> pendingQuestions(String userId, String lessonUid) =>
      _pending(userId, threadKind, 'lesson_uid', lessonUid);

  /// Replies to [threadId] still waiting to be sent.
  Stream<List<PendingPost>> pendingReplies(String userId, String threadId) =>
      _pending(userId, replyKind, 'thread_id', threadId);

  Stream<List<PendingPost>> _pending(String userId, String kind, String field, String value) => _outbox
      .watchPending(userId, kind)
      .map(
        (rows) => [
          for (final row in rows)
            if ((jsonDecode(row.payload) as Map)[field] == value) _toPending(row),
        ],
      );

  static PendingPost _toPending(OutboxRow row) {
    final p = (jsonDecode(row.payload) as Map).cast<String, Object?>();
    return PendingPost(
      localId: p['local_id']! as String,
      title: p['title'] as String?,
      body: p['body']! as String,
      createdAt: DateTime.tryParse(p['created_at'] as String? ?? '') ?? row.createdAt,
    );
  }

  /// Refused questions and replies of a lesson.
  Stream<List<RefusedPost>> refused(String userId, String lessonUid) =>
      (_db.select(_db.syncState)..where((s) => s.key.equals(refusedKey(userId, lessonUid)))).watchSingleOrNull().map(
        (row) => row == null
            ? const []
            : [
                for (final item in jsonDecode(row.value) as List)
                  RefusedPost.fromJson((item as Map).cast<String, Object?>()),
              ],
      );

  Future<void> dismissRefused(String userId, String lessonUid, String localId) => _db.transaction(() async {
    final key = refusedKey(userId, lessonUid);
    final row = await (_db.select(_db.syncState)..where((s) => s.key.equals(key))).getSingleOrNull();
    if (row == null) return;
    final kept = [
      for (final item in jsonDecode(row.value) as List)
        if ((item as Map)['local_id'] != localId) item,
    ];
    if (kept.isEmpty) {
      await (_db.delete(_db.syncState)..where((s) => s.key.equals(key))).go();
    } else {
      await _db
          .into(_db.syncState)
          .insertOnConflictUpdate(SyncStateCompanion.insert(key: key, value: jsonEncode(kept)));
    }
  });
}

/// Sends queued questions (`POST /lessons/{uid}/threads`) or replies (`POST /threads/{id}/replies`) in the
/// order they were written, one request each, stopping at the first one that must wait (so a burst of replies
/// written offline doesn't go out of order). A refusal that won't change by retrying is recorded for the
/// screen ([RefusedPost]) and the row dropped; one worth retrying (offline, server trouble, rate limit, a busy
/// lock, a suspended account, an ended session) leaves it and the rest queued.
class QaPostHandler implements OutboxHandler {
  QaPostHandler.thread(this._api, this._db) : kind = QaRepository.threadKind;
  QaPostHandler.reply(this._api, this._db) : kind = QaRepository.replyKind;

  final Dio _api;
  final AppDatabase _db;

  @override
  final String kind;

  @override
  int get batchSize => 20;

  /// Access ended or the thing is gone: these codes mean "never", whatever their status.
  static const _finalCodes = {
    'enrollment.required',
    'enrollment.revoked',
    'enrollment.course_taken_down',
    'qa.access_required',
    'qa.thread_hidden',
    'lesson.not_found',
  };

  static bool isRetryable(ApiException e) {
    if (_finalCodes.contains(e.code)) return false;
    return e.isNetwork || e.status >= 500 || const {401, 403, 408, 409, 425, 429}.contains(e.status);
  }

  @override
  Future<OutboxResult> send(List<OutboxRow> rows) async {
    final sent = <OutboxRow>[];
    final dropped = <OutboxRow>[];
    for (final row in rows) {
      final p = (jsonDecode(row.payload) as Map).cast<String, Object?>();
      final isThread = kind == QaRepository.threadKind;
      try {
        await ApiException.guard(
          () => isThread
              ? _api.post<Object?>(
                  '/lessons/${p['lesson_uid']}/threads',
                  data: {'title': p['title'], 'body': p['body']},
                )
              : _api.post<Object?>('/threads/${p['thread_id']}/replies', data: {'body': p['body']}),
        );
        sent.add(row);
      } on ApiException catch (e) {
        if (isRetryable(e)) break; // this one and the later ones wait for the next run, in order
        await _recordRefusal(row, p, e);
        dropped.add(row);
      }
    }
    return OutboxResult(sent: sent, dropped: dropped);
  }

  Future<void> _recordRefusal(OutboxRow row, Map<String, Object?> p, ApiException e) {
    final lessonUid = p['lesson_uid'] as String?;
    if (lessonUid == null) return Future.value(); // a row from before replies carried their lesson
    final key = QaRepository.refusedKey(row.userId, lessonUid);
    return _db.transaction(() async {
      final existing = await (_db.select(_db.syncState)..where((s) => s.key.equals(key))).getSingleOrNull();
      final list = existing == null ? <Object?>[] : jsonDecode(existing.value) as List;
      list.add(
        RefusedPost(
          localId: p['local_id']! as String,
          title: p['title'] as String?,
          body: p['body']! as String,
          code: e.code,
          message: e.fieldError('body') ?? e.fieldError('title') ?? e.title,
          threadId: p['thread_id'] as String?,
        ).toJson(),
      );
      await _db
          .into(_db.syncState)
          .insertOnConflictUpdate(SyncStateCompanion.insert(key: key, value: jsonEncode(list)));
    });
  }
}
