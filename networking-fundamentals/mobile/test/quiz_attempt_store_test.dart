import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/auth/courses/quiz_attempt_store.dart';

import 'support/quiz_fakes.dart';

QuizAttemptRecord _record({
  String uid = 'uid-a',
  String attemptId = 'attempt-1',
  String quizId = 'quiz-1',
  QuizType quizType = QuizType.lesson,
  int questionCount = 10,
  int lastViewedIndex = 2,
}) {
  return QuizAttemptRecord(
    uid: uid,
    attemptId: attemptId,
    quizId: quizId,
    quizType: quizType,
    questionCount: questionCount,
    lastViewedIndex: lastViewedIndex,
  );
}

void main() {
  test('persists recovery metadata keyed by uid and quiz id', () async {
    final storage = MemoryQuizAttemptStorage();
    final store = QuizAttemptStore(storage: storage);

    final record = _record(
      uid: 'uid-a',
      attemptId: 'attempt-abc',
      quizId: 'quiz-lesson-1',
      quizType: QuizType.finalQuiz,
      questionCount: 20,
      lastViewedIndex: 7,
    );
    await store.write(record);

    final restored = await store.read(uid: 'uid-a', quizId: 'quiz-lesson-1');
    expect(restored, isNotNull);
    expect(restored!.uid, 'uid-a');
    expect(restored.attemptId, 'attempt-abc');
    expect(restored.quizId, 'quiz-lesson-1');
    expect(restored.quizType, QuizType.finalQuiz);
    expect(restored.questionCount, 20);
    expect(restored.lastViewedIndex, 7);

    // The record is server-recovery metadata only: no answers or grades.
    final raw = storage.values.values.single;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    expect(decoded.keys.toSet(), {
      'version',
      'uid',
      'attemptId',
      'quizId',
      'quizType',
      'questionCount',
      'lastViewedIndex',
    });
    expect(decoded['quizType'], 'final');
  });

  test('isolates users and supports multiple quizzes per user', () async {
    final storage = MemoryQuizAttemptStorage();
    final store = QuizAttemptStore(storage: storage);

    await store.write(
      _record(uid: 'uid-a', quizId: 'quiz-1', attemptId: 'a-1'),
    );
    await store.write(
      _record(
        uid: 'uid-a',
        quizId: 'quiz-2',
        attemptId: 'a-2',
        quizType: QuizType.finalQuiz,
      ),
    );
    await store.write(
      _record(uid: 'uid-b', quizId: 'quiz-1', attemptId: 'b-1'),
    );

    expect(
      (await store.read(uid: 'uid-a', quizId: 'quiz-1'))?.attemptId,
      'a-1',
    );
    expect(
      (await store.read(uid: 'uid-a', quizId: 'quiz-2'))?.attemptId,
      'a-2',
    );
    expect(
      (await store.read(uid: 'uid-b', quizId: 'quiz-1'))?.attemptId,
      'b-1',
    );
    expect(await store.read(uid: 'uid-c', quizId: 'quiz-1'), isNull);

    await store.clear(uid: 'uid-a', quizId: 'quiz-1');
    expect(await store.read(uid: 'uid-a', quizId: 'quiz-1'), isNull);
    expect(
      (await store.read(uid: 'uid-a', quizId: 'quiz-2'))?.attemptId,
      'a-2',
    );
    expect(
      (await store.read(uid: 'uid-b', quizId: 'quiz-1'))?.attemptId,
      'b-1',
    );

    await store.clearUser('uid-a');
    expect(await store.read(uid: 'uid-a', quizId: 'quiz-2'), isNull);
    expect(
      (await store.read(uid: 'uid-b', quizId: 'quiz-1'))?.attemptId,
      'b-1',
    );
  });

  test(
    'ignores corrupt JSON, invalid fields, and mismatched identities',
    () async {
      final storage = MemoryQuizAttemptStorage();
      final store = QuizAttemptStore(storage: storage);

      await store.write(_record(uid: 'uid-a', quizId: 'quiz-1'));
      final key = storage.values.keys.single;

      storage.values[key] = '{not valid json';
      expect(await store.read(uid: 'uid-a', quizId: 'quiz-1'), isNull);

      storage.values[key] = jsonEncode(<String, dynamic>{
        'version': 1,
        'uid': 'uid-other',
        'attemptId': 'attempt-1',
        'quizId': 'quiz-1',
        'quizType': 'lesson',
        'questionCount': 10,
        'lastViewedIndex': 0,
      });
      expect(await store.read(uid: 'uid-a', quizId: 'quiz-1'), isNull);

      storage.values[key] = jsonEncode(<String, dynamic>{
        'version': 1,
        'uid': 'uid-a',
        'attemptId': 'attempt-1',
        'quizId': 'quiz-1',
        'quizType': 'lesson',
        'questionCount': 10,
        'lastViewedIndex': 10,
      });
      expect(await store.read(uid: 'uid-a', quizId: 'quiz-1'), isNull);

      storage.values[key] = jsonEncode(<String, dynamic>{
        'version': 1,
        'uid': 'uid-a',
        'attemptId': 'attempt-1',
        'quizId': 'quiz-1',
        'quizType': 'unknown-type',
        'questionCount': 10,
        'lastViewedIndex': 0,
      });
      expect(await store.read(uid: 'uid-a', quizId: 'quiz-1'), isNull);
    },
  );

  test('does not persist invalid records or blank identities', () async {
    final storage = MemoryQuizAttemptStorage();
    final store = QuizAttemptStore(storage: storage);

    await store.write(_record(uid: '', quizId: 'quiz-1'));
    await store.write(_record(uid: 'uid-a', quizId: ''));
    await store.write(
      _record(uid: 'uid-a', quizId: 'quiz-1', lastViewedIndex: -1),
    );
    await store.write(
      _record(uid: 'uid-a', quizId: 'quiz-1', questionCount: 0),
    );
    expect(storage.values, isEmpty);

    await store.clear(uid: ' ', quizId: 'quiz-1');
    await store.clearUser('  ');
    expect(storage.values, isEmpty);
    expect(await store.read(uid: ' ', quizId: 'quiz-1'), isNull);
  });

  test('treats persistence failures as best effort', () async {
    final storage = MemoryQuizAttemptStorage();
    final store = QuizAttemptStore(storage: storage);

    storage.failWrites = true;
    await expectLater(
      store.write(_record(uid: 'uid-a', quizId: 'quiz-1')),
      completes,
    );
    expect(storage.values, isEmpty);

    storage.failWrites = false;
    await store.write(
      _record(uid: 'uid-a', quizId: 'quiz-1', attemptId: 'a-1'),
    );

    storage.failRemoves = true;
    await expectLater(store.clear(uid: 'uid-a', quizId: 'quiz-1'), completes);
    await expectLater(store.clearUser('uid-a'), completes);
    expect(
      (await store.read(uid: 'uid-a', quizId: 'quiz-1'))?.attemptId,
      'a-1',
    );

    storage.failKeys = true;
    await expectLater(store.clearUser('uid-a'), completes);
  });
}
