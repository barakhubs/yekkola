import 'dart:math';

import 'package:dio/dio.dart' show RequestOptions;
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yekkola/core/db/app_database.dart';
import 'package:yekkola/core/providers.dart';
import 'package:yekkola/core/sync/outbox.dart';
import 'package:yekkola/core/sync/sync_engine.dart';
import 'package:yekkola/features/auth/domain/app_user.dart';
import 'package:yekkola/features/auth/domain/auth_state.dart';
import 'package:yekkola/features/community/data/qa_repository.dart';

import '../../support/fake_api.dart';

const _user = '01JUSER00000000000000000000';
const _lesson = '01JLESSONQA000000000000000';
const _thread = '01JTHREAD00000000000000000';

void main() {
  late AppDatabase db;
  late OutboxStore outbox;
  late DateTime now;

  setUp(() {
    db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    now = DateTime.utc(2026, 11, 28, 10);
    outbox = OutboxStore(db, clock: () => now);
  });

  tearDown(() => db.close());

  (QaRepository, SyncEngine, FakeApi) setup(FakeResponse Function(RequestOptions r, Map<String, Object?>? b) answer) {
    final api = FakeApi(answer);
    final container = makeContainer(
      api,
      initial: SignedIn(user: AppUser.fromJson(userJson()), token: 't'),
    );
    addTearDown(container.dispose);
    final dio = container.read(dioProvider);
    return (
      QaRepository(db, outbox),
      SyncEngine(
        outbox: outbox,
        handlers: [QaPostHandler.thread(dio, db), QaPostHandler.reply(dio, db)],
        currentUserId: () => _user,
        random: Random(1),
      ),
      api,
    );
  }

  test('a question asked offline waits, then is sent once the API is reachable', () async {
    var online = false;
    final (repo, engine, api) = setup((r, _) => online ? const FakeResponse(200, {'data': {}}) : throw Exception());

    await repo.ask(_user, _lesson, title: 'Pourquoi x² ?', body: 'Je ne comprends pas la règle.');
    expect((await repo.pendingQuestions(_user, _lesson).first).single.title, 'Pourquoi x² ?');

    await engine.flush(); // offline: stays queued
    expect(await repo.pendingQuestions(_user, _lesson).first, hasLength(1));

    online = true;
    now = now.add(const Duration(hours: 1)); // past the backoff
    await engine.flush();

    expect(await repo.pendingQuestions(_user, _lesson).first, isEmpty);
    final sent = api.requests.where((r) => r.method == 'POST').toList();
    expect(sent.last.path, endsWith('/lessons/$_lesson/threads'));
    expect(api.bodies.last, {'title': 'Pourquoi x² ?', 'body': 'Je ne comprends pas la règle.'});
  });

  test('two replies keep their own rows and order (never merged into one)', () async {
    final (repo, engine, api) = setup((r, _) => const FakeResponse(200, {'data': {}}));

    await repo.reply(_user, _thread, lessonUid: _lesson, body: 'Première');
    await repo.reply(_user, _thread, lessonUid: _lesson, body: 'Deuxième');
    expect((await repo.pendingReplies(_user, _thread).first).map((p) => p.body), ['Première', 'Deuxième']);

    await engine.flush();
    expect(api.bodies.map((b) => b?['body']), ['Première', 'Deuxième']);
    expect(await repo.pendingReplies(_user, _thread).first, isEmpty);
  });

  test('a final refusal drops the row and gives the text back with the reason', () async {
    final (repo, engine, _) = setup(
      (r, _) => const FakeResponse(422, {
        'code': 'validation.failed',
        'title': 'Données invalides.',
        'errors': {
          'body': ['Le texte doit contenir au moins 2 caractères.'],
        },
      }),
    );

    await repo.reply(_user, _thread, lessonUid: _lesson, body: 'x');
    await engine.flush();

    expect(await repo.pendingReplies(_user, _thread).first, isEmpty);
    final refused = (await repo.refused(_user, _lesson).first).single;
    expect(refused.body, 'x');
    expect(refused.threadId, _thread);
    expect(refused.message, 'Le texte doit contenir au moins 2 caractères.');

    await repo.dismissRefused(_user, _lesson, refused.localId);
    expect(await repo.refused(_user, _lesson).first, isEmpty);
  });

  test('a server error keeps the question queued (retried later, not lost)', () async {
    final (repo, engine, _) = setup((r, _) => const FakeResponse(503, {'code': 'server_error'}));

    await repo.ask(_user, _lesson, title: 'Titre ok', body: 'Corps ok');
    await engine.flush();

    expect(await repo.pendingQuestions(_user, _lesson).first, hasLength(1));
    expect(await repo.refused(_user, _lesson).first, isEmpty);
  });

  test('a busy lock (409 request.busy) keeps the reply queued; an ended enrollment gives the text back', () async {
    var code = 'request.busy';
    final (repo, engine, _) = setup(
      (r, _) => FakeResponse(code == 'request.busy' ? 409 : 403, {'code': code, 'title': 'Refusé.'}),
    );

    await repo.reply(_user, _thread, lessonUid: _lesson, body: 'Une réponse');
    await engine.flush();
    expect(await repo.pendingReplies(_user, _thread).first, hasLength(1));
    expect(await repo.refused(_user, _lesson).first, isEmpty);

    code = 'enrollment.required';
    now = now.add(const Duration(hours: 1));
    await engine.flush();
    expect(await repo.pendingReplies(_user, _thread).first, isEmpty);
    expect((await repo.refused(_user, _lesson).first).single.code, 'enrollment.required');
  });

  test('a suspended account (403 without an access code) keeps its questions queued', () async {
    final (repo, engine, _) = setup((r, _) => const FakeResponse(403, {'code': 'account.suspended'}));

    await repo.ask(_user, _lesson, title: 'Titre ok', body: 'Corps ok');
    await engine.flush();

    expect(await repo.pendingQuestions(_user, _lesson).first, hasLength(1));
    expect(await repo.refused(_user, _lesson).first, isEmpty);
  });

  test('replies go out in order: a first one that must wait holds back the next', () async {
    var calls = 0;
    final (repo, engine, api) = setup((r, _) {
      calls++;
      return calls == 1 ? const FakeResponse(429, {'code': 'rate_limited'}) : const FakeResponse(200, {'data': {}});
    });

    await repo.reply(_user, _thread, lessonUid: _lesson, body: 'Première');
    await repo.reply(_user, _thread, lessonUid: _lesson, body: 'Deuxième');
    await engine.flush();

    expect(api.bodies.map((b) => b?['body']), ['Première']); // the second never went before the first
    expect((await repo.pendingReplies(_user, _thread).first).map((p) => p.body), ['Première', 'Deuxième']);

    now = now.add(const Duration(hours: 1));
    await engine.flush();
    expect(api.bodies.map((b) => b?['body']), ['Première', 'Première', 'Deuxième']);
    expect(await repo.pendingReplies(_user, _thread).first, isEmpty);
  });
}
