import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/auth/courses/quiz_attempt_store.dart';
import 'package:networking_fundamentals/features/auth/session_cleanup.dart';
import 'package:networking_fundamentals/features/content/data/content_cache.dart';

import 'support/quiz_fakes.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth(this.currentUser, {this.onSignOut});

  @override
  final User? currentUser;

  final Future<void> Function()? onSignOut;
  int signOutCalls = 0;
  bool throwOnSignOut = false;

  @override
  Future<void> signOut() async {
    signOutCalls += 1;
    if (throwOnSignOut) {
      throw StateError('sign out failed');
    }
    await onSignOut?.call();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingCacheStore implements ContentCacheStore {
  final Set<String> clearedAccounts = <String>{};

  @override
  Future<void> clearAccount(String uid) async {
    clearedAccounts.add(uid);
  }

  @override
  Future<void> pruneVersions(String activeVersion) async {}

  @override
  Future<CachedContentPointer?> readPointer() async => null;

  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> writePointer(CachedContentPointer pointer) async {}

  @override
  Future<void> write(String key, String value) async {}
}

QuizAttemptRecord _record({required String uid, required String quizId}) {
  return QuizAttemptRecord(
    uid: uid,
    attemptId: 'attempt-$uid-$quizId',
    quizId: quizId,
    quizType: QuizType.lesson,
    questionCount: 10,
    lastViewedIndex: 1,
  );
}

void main() {
  test(
    'sign-out clears the current user quiz recovery and unlock state before signing out',
    () async {
      final storage = MemoryQuizAttemptStorage();
      final quizStore = QuizAttemptStore(storage: storage);
      await quizStore.write(_record(uid: 'uid-a', quizId: 'quiz-1'));
      await quizStore.write(_record(uid: 'uid-a', quizId: 'quiz-2'));
      await quizStore.write(_record(uid: 'uid-b', quizId: 'quiz-1'));

      final cache = _RecordingCacheStore();
      var persistenceCleared = false;
      late _FakeFirebaseAuth auth;
      auth = _FakeFirebaseAuth(
        _FakeUser('uid-a'),
        onSignOut: () async {
          // Account-scoped state must already be gone when Auth signs out.
          expect(cache.clearedAccounts, contains('uid-a'));
          expect(
            await quizStore.read(uid: 'uid-a', quizId: 'quiz-1'),
            isNull,
          );
          expect(
            await quizStore.read(uid: 'uid-a', quizId: 'quiz-2'),
            isNull,
          );
        },
      );

      final cleared = await SessionCleanup.signOutAndClear(
        auth: auth,
        clearFirestorePersistence: () async {
          persistenceCleared = true;
        },
        contentCacheStore: cache,
        quizAttemptStore: quizStore,
      );

      expect(cleared, isTrue);
      expect(persistenceCleared, isTrue);
      expect(auth.signOutCalls, 1);
      expect(cache.clearedAccounts, <String>{'uid-a'});
      expect(await quizStore.read(uid: 'uid-b', quizId: 'quiz-1'), isNotNull);
    },
  );

  test('persistence failure still signs out and reports success', () async {
    final cache = _RecordingCacheStore();
    final auth = _FakeFirebaseAuth(_FakeUser('uid-a'));
    var signOutCalls = 0;

    final cleared = await SessionCleanup.signOutAndClear(
      auth: auth,
      clearFirestorePersistence: () async {
        throw StateError('persistence disabled');
      },
      signOut: () async {
        signOutCalls += 1;
      },
      contentCacheStore: cache,
      quizAttemptStore: QuizAttemptStore(
        storage: MemoryQuizAttemptStorage(),
      ),
    );

    expect(cleared, isTrue);
    expect(signOutCalls, 1);
    expect(auth.signOutCalls, 0);
    expect(cache.clearedAccounts, <String>{'uid-a'});
  });

  test('sign-out failure returns false after local cleanup', () async {
    final cache = _RecordingCacheStore();
    final storage = MemoryQuizAttemptStorage();
    final quizStore = QuizAttemptStore(storage: storage);
    await quizStore.write(_record(uid: 'uid-a', quizId: 'quiz-1'));
    final auth = _FakeFirebaseAuth(_FakeUser('uid-a'))
      ..throwOnSignOut = true;

    final cleared = await SessionCleanup.signOutAndClear(
      auth: auth,
      clearFirestorePersistence: () async {},
      contentCacheStore: cache,
      quizAttemptStore: quizStore,
    );

    expect(cleared, isFalse);
    expect(cache.clearedAccounts, <String>{'uid-a'});
    expect(await quizStore.read(uid: 'uid-a', quizId: 'quiz-1'), isNull);
  });

  test('guest sign-out skips account-scoped cleanup', () async {
    final cache = _RecordingCacheStore();
    var persistenceCleared = false;
    final auth = _FakeFirebaseAuth(null);

    final cleared = await SessionCleanup.signOutAndClear(
      auth: auth,
      clearFirestorePersistence: () async {
        persistenceCleared = true;
      },
      contentCacheStore: cache,
      quizAttemptStore: QuizAttemptStore(
        storage: MemoryQuizAttemptStorage(),
      ),
    );

    expect(cleared, isTrue);
    expect(persistenceCleared, isTrue);
    expect(cache.clearedAccounts, isEmpty);
    expect(auth.signOutCalls, 1);
  });
}
