import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpDate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_api.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart'
    as models;
import 'package:networking_fundamentals/features/auth/courses/quiz_attempt_store.dart';
import 'package:networking_fundamentals/features/auth/courses/quiz_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/quiz_timer.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'support/quiz_fakes.dart';

const String _quizId = 'quiz-lesson-1';
const String _uid = 'uid-learner';

final DateTime _baseTime = DateTime.utc(2026, 1, 1, 10);
final DateTime _deadlineAt = DateTime.utc(2026, 1, 1, 10, 15);
final RegExp _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

models.QuizOption _option(String id) {
  return models.QuizOption(
    optionId: id,
    text: models.LocalizedText(en: 'Option $id', ar: 'خيار $id'),
  );
}

models.QuizQuestion _question({
  int index = 0,
  String? questionId,
  String type = 'mcq',
  String? promptEn,
}) {
  final options = type == 'true_false'
      ? <models.QuizOption>[_option('true'), _option('false')]
      : <models.QuizOption>[_option('a'), _option('b')];
  return models.QuizQuestion(
    questionIndex: index,
    questionId: questionId ?? 'q-$index',
    type: type,
    prompt: models.LocalizedText(
      en: promptEn ?? 'Question $index',
      ar: 'سؤال $index',
    ),
    options: options,
  );
}

models.AcknowledgedAnswer _ack(String selectedOptionId, int revision) {
  return models.AcknowledgedAnswer(
    selectedOptionId: selectedOptionId,
    answerRevision: revision,
    savedAt: _baseTime,
  );
}

models.QuizStartResponse _startResponse({
  String attemptId = 'attempt-1',
  String quizId = _quizId,
  int questionCount = 2,
  DateTime? deadlineAt,
  models.QuizQuestion? question,
}) {
  return models.QuizStartResponse(
    attemptId: attemptId,
    quizId: quizId,
    questionCount: questionCount,
    startedAt: _baseTime,
    deadlineAt: deadlineAt ?? _deadlineAt,
    status: 'active',
    question: question ?? _question(),
  );
}

models.QuizStatusResponse _statusResponse({
  String attemptId = 'attempt-1',
  String quizId = _quizId,
  String status = 'active',
  int questionIndex = 0,
  DateTime? deadlineAt,
  models.AcknowledgedAnswer? acknowledgedAnswer,
  models.QuizQuestion? question,
}) {
  return models.QuizStatusResponse(
    attemptId: attemptId,
    quizId: quizId,
    status: status,
    deadlineAt: deadlineAt ?? _deadlineAt,
    question: question ?? _question(index: questionIndex),
    acknowledgedAnswer: acknowledgedAnswer,
  );
}

models.AnswerSaveResponse _saveResponse(models.AnswerSaveRequest request) {
  return models.AnswerSaveResponse(
    attemptId: request.attemptId,
    questionId: request.questionId,
    selectedOptionId: request.selectedOptionId,
    answerRevision: request.expectedRevision + 1,
    savedAt: _baseTime,
  );
}

models.FinishQuizResponse _finishResponse({
  required String attemptId,
  String quizId = _quizId,
  String status = 'finalized',
}) {
  return models.FinishQuizResponse(
    attemptId: attemptId,
    quizId: quizId,
    status: status,
    correctCount: 1,
    questionCount: 2,
    scorePercent: 50,
    passed: false,
    finalizedAt: _baseTime,
    review: const <models.ReviewItem>[
      models.ReviewItem(
        questionId: 'q-0',
        selectedOptionId: 'a',
        correctOptionId: 'b',
        isCorrect: false,
        explanation: models.LocalizedText(en: 'Because', ar: 'لأن'),
      ),
    ],
  );
}

Future<void> _seedRecord(
  MemoryQuizAttemptStorage storage, {
  String uid = _uid,
  String attemptId = 'attempt-old',
  String quizId = _quizId,
  QuizType quizType = QuizType.lesson,
  int questionCount = 2,
  int lastViewedIndex = 0,
}) async {
  await QuizAttemptStore(storage: storage).write(
    QuizAttemptRecord(
      uid: uid,
      attemptId: attemptId,
      quizId: quizId,
      quizType: quizType,
      questionCount: questionCount,
      lastViewedIndex: lastViewedIndex,
    ),
  );
}

Future<GlobalKey<QuizScreenState>> _pumpQuiz(
  WidgetTester tester, {
  required AssessmentApi api,
  required MemoryQuizAttemptStorage storage,
  String quizId = _quizId,
  QuizType quizType = QuizType.lesson,
  String uid = _uid,
  Duration Function()? monotonicClock,
  DateTime Function()? wallClock,
  Locale locale = const Locale('en'),
  ValueChanged<models.FinishQuizResponse>? onFinished,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final key = GlobalKey<QuizScreenState>();
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: QuizScreen(
        key: key,
        quizId: quizId,
        quizType: quizType,
        quizTitle: 'Test quiz',
        assessmentApi: api,
        attemptStore: QuizAttemptStore(storage: storage),
        currentUid: () => uid,
        monotonicClock: monotonicClock ?? () => Duration.zero,
        wallClock: wallClock ?? () => _baseTime,
        onFinished: onFinished,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key;
}

Future<void> _disposeQuiz(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

Future<void> _resumeApp(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await tester.pump();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

Finder _optionFinder(String optionId) {
  return find.byKey(ValueKey('quiz-option-$optionId'));
}

class _CloseTrackingHttpClient extends http.BaseClient {
  int closeCalls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw StateError('Unexpected HTTP request: ${request.url}');
  }

  @override
  void close() {
    closeCalls += 1;
    super.close();
  }
}

void main() {
  testWidgets(
    'starts a quiz, shows first question, and only saves explicitly',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onSave: (request) async => ApiSuccess(_saveResponse(request)),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      expect(api.startRequests, hasLength(1));
      expect(api.startRequests.single.quizId, _quizId);
      expect(api.startRequests.single.idempotencyKey, matches(_uuidV4));
      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(find.text('Question 0'), findsOneWidget);
      expect(find.text('Time left: 15:00'), findsOneWidget);
      expect(find.text('Answer saved'), findsNothing);
      expect(api.saveRequests, isEmpty);
      expect(
        tester
            .widget<ElevatedButton>(
              find.byKey(const ValueKey('quiz-save-button')),
            )
            .onPressed,
        isNull,
      );

      final record = await QuizAttemptStore(storage: storage)
          .read(uid: _uid, quizId: _quizId);
      expect(record?.attemptId, 'attempt-1');
      expect(record?.questionCount, 2);
      expect(record?.lastViewedIndex, 0);

      await tester.tap(_optionFinder('a'));
      await tester.pump();

      expect(api.saveRequests, isEmpty);
      expect(find.text('Selected locally — not saved yet.'), findsOneWidget);
      expect(find.text('Answer saved'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(1));
      final first = api.saveRequests.single;
      expect(first.attemptId, 'attempt-1');
      expect(first.questionId, 'q-0');
      expect(first.selectedOptionId, 'a');
      expect(first.expectedRevision, 0);
      expect(first.idempotencyKey, matches(_uuidV4));
      expect(find.text('Answer saved'), findsOneWidget);
      expect(find.text('Selected locally — not saved yet.'), findsNothing);

      await tester.tap(_optionFinder('b'));
      await tester.pump();
      expect(find.text('Answer saved'), findsNothing);
      expect(find.text('Selected locally — not saved yet.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(2));
      final second = api.saveRequests.last;
      expect(second.expectedRevision, 1);
      expect(second.selectedOptionId, 'b');
      expect(second.idempotencyKey, matches(_uuidV4));
      expect(second.idempotencyKey, isNot(first.idempotencyKey));
      expect(find.text('Answer saved'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets('supports true_false questions and validates option IDs', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onStart: (request) async => ApiSuccess(
        _startResponse(
          questionCount: 1,
          question: _question(type: 'true_false', promptEn: 'Is this true?'),
        ),
      ),
      onSave: (request) async => ApiSuccess(_saveResponse(request)),
    );
    final storage = MemoryQuizAttemptStorage();

    await _pumpQuiz(tester, api: api, storage: storage);

    expect(find.text('TRUE / FALSE'), findsOneWidget);
    expect(find.text('Is this true?'), findsOneWidget);
    expect(_optionFinder('true'), findsOneWidget);
    expect(_optionFinder('false'), findsOneWidget);

    await tester.tap(_optionFinder('true'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
    await tester.pumpAndSettle();

    expect(api.saveRequests.single.selectedOptionId, 'true');
    expect(find.text('Answer saved'), findsOneWidget);

    await _disposeQuiz(tester);
  });

  testWidgets(
    'recovers an active attempt through status and restores acknowledged answer and revision',
    (tester) async {
      final storage = MemoryQuizAttemptStorage();
      await _seedRecord(
        storage,
        attemptId: 'attempt-old',
        questionCount: 3,
        lastViewedIndex: 1,
      );
      final api = FakeQuizApi(
        onStatus: (quizId, questionIndex) async {
          return ApiSuccess(
            _statusResponse(
              attemptId: 'attempt-old',
              questionIndex: 1,
              deadlineAt: _baseTime.add(const Duration(minutes: 7)),
              acknowledgedAnswer: _ack('b', 3),
            ),
          );
        },
        onSave: (request) async => ApiSuccess(_saveResponse(request)),
      );

      await _pumpQuiz(tester, api: api, storage: storage);

      expect(api.startRequests, isEmpty);
      expect(api.statusRequests, hasLength(1));
      expect(api.statusRequests.single.quizId, _quizId);
      expect(api.statusRequests.single.questionIndex, '1');
      expect(find.text('Question 2 of 3'), findsOneWidget);
      expect(find.text('Time left: 07:00'), findsOneWidget);
      expect(find.text('Answer saved'), findsOneWidget);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(1));
      final request = api.saveRequests.single;
      expect(request.attemptId, 'attempt-old');
      expect(request.questionId, 'q-1');
      expect(request.expectedRevision, 3);
      expect(request.selectedOptionId, 'a');
      expect(find.text('Answer saved'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'navigates questions with status checks and protects unsaved selections',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onStatus: (quizId, questionIndex) async => ApiSuccess(
          _statusResponse(questionIndex: int.parse(questionIndex ?? '0')),
        ),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      expect(find.text('Selected locally — not saved yet.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quiz-next-button')));
      await tester.pumpAndSettle();

      expect(find.text('Discard unsaved selection?'), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();

      expect(find.byType(QuizScreen), findsOneWidget);
      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(find.text('Selected locally — not saved yet.'), findsOneWidget);
      expect(api.statusRequests, isEmpty);

      await tester.tap(find.byKey(const ValueKey('quiz-next-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(1));
      expect(api.statusRequests.single.questionIndex, '1');
      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('Question 1'), findsOneWidget);
      expect(find.text('Selected locally — not saved yet.'), findsNothing);
      expect(find.text('Select an answer, then save it.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quiz-previous-button')));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(2));
      expect(api.statusRequests.last.questionIndex, '0');
      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(find.text('Question 0'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'failed save keeps selection and retries the same request key until selection changes',
    (tester) async {
      var saveCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onSave: (request) async {
          saveCalls += 1;
          if (saveCalls <= 2) {
            return const ApiFailure('NETWORK_ERROR', 'offline', 0);
          }
          return ApiSuccess(_saveResponse(request));
        },
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(1));
      final firstKey = api.saveRequests.single.idempotencyKey;
      expect(
        find.text(
          'Cannot reach the server. Check your connection and try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Answer saved'), findsNothing);
      expect(find.text('Selected locally — not saved yet.'), findsOneWidget);

      await tester.tap(_optionFinder('b'));
      await tester.pump();
      expect(
        find.text(
          'Cannot reach the server. Check your connection and try again.',
        ),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(2));
      final second = api.saveRequests.last;
      expect(second.selectedOptionId, 'b');
      expect(second.expectedRevision, 0);
      expect(second.idempotencyKey, isNot(firstKey));
      expect(find.text('Answer saved'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('quiz-retry-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(3));
      final retry = api.saveRequests.last;
      expect(retry.attemptId, second.attemptId);
      expect(retry.questionId, second.questionId);
      expect(retry.selectedOptionId, second.selectedOptionId);
      expect(retry.expectedRevision, second.expectedRevision);
      expect(retry.idempotencyKey, second.idempotencyKey);
      expect(find.text('Answer saved'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets('disables duplicate save taps while a save is in flight', (
    tester,
  ) async {
    final gate = Completer<ApiResult<models.AnswerSaveResponse>>();
    models.AnswerSaveRequest? pendingRequest;
    final api = FakeQuizApi(
      onStart: (request) async => ApiSuccess(_startResponse()),
      onSave: (request) {
        pendingRequest = request;
        return gate.future;
      },
    );
    final storage = MemoryQuizAttemptStorage();

    await _pumpQuiz(tester, api: api, storage: storage);

    await tester.tap(_optionFinder('a'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
    await tester.pump();

    expect(api.saveRequests, hasLength(1));
    expect(find.text('Saving answer...'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
    await tester.pump();
    expect(api.saveRequests, hasLength(1));

    gate.complete(ApiSuccess(_saveResponse(pendingRequest!)));
    await tester.pumpAndSettle();
    expect(find.text('Answer saved'), findsOneWidget);

    await _disposeQuiz(tester);
  });

  testWidgets(
    'revision conflict refreshes status and uses the server acknowledgement next',
    (tester) async {
      var saveCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onSave: (request) async {
          saveCalls += 1;
          if (saveCalls == 1) {
            return const ApiFailure(
              'ANSWER_REVISION_CONFLICT',
              'stale revision',
              409,
            );
          }
          return ApiSuccess(_saveResponse(request));
        },
        onStatus: (quizId, questionIndex) async => ApiSuccess(
          _statusResponse(questionIndex: 0, acknowledgedAnswer: _ack('b', 5)),
        ),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(1));
      final conflictedKey = api.saveRequests.single.idempotencyKey;
      expect(api.statusRequests, hasLength(1));
      expect(api.statusRequests.single.questionIndex, '0');
      expect(
        find.text(
          'Your answer changed on the server. The question was refreshed; choose your answer again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Answer saved'), findsOneWidget);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(2));
      final retried = api.saveRequests.last;
      expect(retried.expectedRevision, 5);
      expect(retried.selectedOptionId, 'a');
      expect(retried.idempotencyKey, isNot(conflictedKey));
      expect(find.text('Answer saved'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'timer zero verifies through status, then finishes with a stable idempotency key',
    (tester) async {
      var elapsed = Duration.zero;
      final finished = <models.FinishQuizResponse>[];
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(
          _startResponse(deadlineAt: _baseTime.add(const Duration(seconds: 5))),
        ),
        onStatus: (quizId, questionIndex) async => ApiSuccess(
          _statusResponse(
            status: 'expired',
            deadlineAt: _baseTime.add(const Duration(seconds: 5)),
          ),
        ),
        onFinish: (request) async => ApiSuccess(
          _finishResponse(attemptId: request.attemptId, status: 'expired'),
        ),
      );
      final storage = MemoryQuizAttemptStorage();

      final key = await _pumpQuiz(
        tester,
        api: api,
        storage: storage,
        monotonicClock: () => elapsed,
        onFinished: finished.add,
      );
      expect(find.text('Time left: 00:05'), findsOneWidget);

      elapsed = const Duration(seconds: 6);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(1));
      expect(api.finishRequests, hasLength(1));
      expect(api.events, ['start', 'status', 'finish']);
      expect(api.finishRequests.single.attemptId, 'attempt-1');
      expect(api.finishRequests.single.idempotencyKey, matches(_uuidV4));
      expect(find.text('Time expired'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('1 of 2 correct'), findsOneWidget);
      expect(finished, hasLength(1));
      expect(key.currentState?.terminalResponse, isNotNull);
      expect(key.currentState?.terminalResponse?.status, 'expired');
      expect(key.currentState?.terminalResponse?.scorePercent, 50);
      expect(key.currentState?.terminalResponse?.passed, isFalse);
      expect(key.currentState?.terminalResponse?.review, hasLength(1));
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNull,
      );

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'expiry goes offline into a retryable connection-required state without finalizing locally',
    (tester) async {
      var elapsed = Duration.zero;
      var statusCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(
          _startResponse(deadlineAt: _baseTime.add(const Duration(seconds: 5))),
        ),
        onStatus: (quizId, questionIndex) async {
          statusCalls += 1;
          if (statusCalls == 1) {
            return const ApiFailure('NETWORK_ERROR', 'offline', 0);
          }
          return ApiSuccess(
            _statusResponse(
              status: 'expired',
              deadlineAt: _baseTime.add(const Duration(seconds: 5)),
            ),
          );
        },
        onFinish: (request) async => ApiSuccess(
          _finishResponse(attemptId: request.attemptId, status: 'expired'),
        ),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(
        tester,
        api: api,
        storage: storage,
        monotonicClock: () => elapsed,
      );

      elapsed = const Duration(seconds: 6);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(1));
      expect(api.finishRequests, isEmpty);
      expect(find.text('Connection required'), findsOneWidget);
      expect(
        find.text(
          'Cannot reach the server. Check your connection and try again.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('quiz-retry-sync-button')),
        findsOneWidget,
      );
      expect(find.text('Time left: 00:00'), findsOneWidget);
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNotNull,
      );

      // No automatic blind retry while offline.
      await tester.pump(const Duration(seconds: 2));
      expect(api.statusRequests, hasLength(1));

      await tester.tap(find.byKey(const ValueKey('quiz-retry-sync-button')));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(2));
      expect(api.finishRequests, hasLength(1));
      expect(api.events, ['start', 'status', 'status', 'finish']);
      expect(find.text('Time expired'), findsOneWidget);
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNull,
      );

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'manual finish guards duplicates, preserves the key on retry, and exposes terminal response',
    (tester) async {
      final firstFinish = Completer<ApiResult<models.FinishQuizResponse>>();
      var finishCalls = 0;
      final finished = <models.FinishQuizResponse>[];
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onFinish: (request) {
          finishCalls += 1;
          if (finishCalls == 1) {
            return firstFinish.future;
          }
          return Future<ApiResult<models.FinishQuizResponse>>.value(
            ApiSuccess(_finishResponse(attemptId: request.attemptId)),
          );
        },
      );
      final storage = MemoryQuizAttemptStorage();

      final key = await _pumpQuiz(
        tester,
        api: api,
        storage: storage,
        onFinished: finished.add,
      );

      await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
      await tester.pump();
      expect(api.finishRequests, hasLength(1));
      expect(find.text('Finishing...'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
      await tester.pump();
      expect(api.finishRequests, hasLength(1));

      firstFinish.complete(const ApiFailure('NETWORK_ERROR', 'offline', 0));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('quiz-retry-finish-button')),
        findsOneWidget,
      );
      expect(find.text('Quiz submitted'), findsNothing);
      expect(finished, isEmpty);
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNotNull,
      );

      await tester.tap(find.byKey(const ValueKey('quiz-retry-finish-button')));
      await tester.pumpAndSettle();

      expect(api.finishRequests, hasLength(2));
      expect(api.finishRequests[1].attemptId, api.finishRequests[0].attemptId);
      expect(
        api.finishRequests[1].idempotencyKey,
        api.finishRequests[0].idempotencyKey,
      );
      expect(api.finishRequests[1].idempotencyKey, matches(_uuidV4));
      expect(find.text('Quiz submitted'), findsOneWidget);
      expect(finished, hasLength(1));
      expect(key.currentState?.terminalResponse?.status, 'finalized');
      expect(key.currentState?.terminalResponse?.review, hasLength(1));
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNull,
      );

      await _disposeQuiz(tester);
    },
  );

  testWidgets('finishing asks before discarding an unsaved selection', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onStart: (request) async => ApiSuccess(_startResponse()),
      onFinish: (request) async =>
          ApiSuccess(_finishResponse(attemptId: request.attemptId)),
    );
    final storage = MemoryQuizAttemptStorage();

    await _pumpQuiz(tester, api: api, storage: storage);

    await tester.tap(_optionFinder('a'));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
    await tester.pumpAndSettle();
    expect(find.text('Finish without saving?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(api.finishRequests, isEmpty);
    expect(find.text('Selected locally — not saved yet.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish without saving'));
    await tester.pumpAndSettle();

    expect(api.saveRequests, isEmpty);
    expect(api.finishRequests, hasLength(1));
    expect(find.text('Quiz submitted'), findsOneWidget);

    await _disposeQuiz(tester);
  });

  testWidgets(
    'stale NOT_FOUND recovery clears metadata and starts after status',
    (tester) async {
      final storage = MemoryQuizAttemptStorage();
      await _seedRecord(storage, attemptId: 'attempt-stale');
      final api = FakeQuizApi(
        onStatus: (quizId, questionIndex) async =>
            const ApiFailure('NOT_FOUND', 'missing attempt', 404),
        onStart: (request) async =>
            ApiSuccess(_startResponse(attemptId: 'attempt-new')),
      );

      await _pumpQuiz(tester, api: api, storage: storage);

      expect(api.events, ['status', 'start']);
      expect(api.statusRequests, hasLength(1));
      expect(api.startRequests, hasLength(1));
      expect(find.text('Question 1 of 2'), findsOneWidget);

      final record = await QuizAttemptStore(storage: storage)
          .read(uid: _uid, quizId: _quizId);
      expect(record?.attemptId, 'attempt-new');

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'expired recovery status finishes the stored attempt through finishQuiz',
    (tester) async {
      final storage = MemoryQuizAttemptStorage();
      await _seedRecord(storage, attemptId: 'attempt-old');
      final api = FakeQuizApi(
        onStatus: (quizId, questionIndex) async => ApiSuccess(
          _statusResponse(attemptId: 'attempt-old', status: 'expired'),
        ),
        onFinish: (request) async => ApiSuccess(
          _finishResponse(attemptId: request.attemptId, status: 'expired'),
        ),
      );

      await _pumpQuiz(tester, api: api, storage: storage);

      expect(api.events, ['status', 'finish']);
      expect(api.finishRequests.single.attemptId, 'attempt-old');
      expect(api.finishRequests.single.idempotencyKey, matches(_uuidV4));
      expect(api.startRequests, isEmpty);
      expect(find.text('Time expired'), findsOneWidget);
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNull,
      );

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'finalized recovery status finishes the stored attempt and shows the server result',
    (tester) async {
      final storage = MemoryQuizAttemptStorage();
      await _seedRecord(storage, attemptId: 'attempt-old');
      final api = FakeQuizApi(
        onStatus: (quizId, questionIndex) async => ApiSuccess(
          _statusResponse(attemptId: 'attempt-old', status: 'finalized'),
        ),
        onFinish: (request) async =>
            ApiSuccess(_finishResponse(attemptId: request.attemptId)),
      );

      await _pumpQuiz(tester, api: api, storage: storage);

      expect(api.events, ['status', 'finish']);
      expect(api.finishRequests.single.attemptId, 'attempt-old');
      expect(api.startRequests, isEmpty);
      expect(find.text('Quiz submitted'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('1 of 2 correct'), findsOneWidget);
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNull,
      );

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'non-retryable finish failure keeps recovery metadata so reopening recovers the terminal result',
    (tester) async {
      var finishCalls = 0;
      final storage = MemoryQuizAttemptStorage();
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onStatus: (quizId, questionIndex) async => ApiSuccess(
          _statusResponse(attemptId: 'attempt-1', status: 'finalized'),
        ),
        onFinish: (request) async {
          finishCalls += 1;
          if (finishCalls == 1) {
            return const ApiFailure('FORBIDDEN', 'not eligible', 403);
          }
          return ApiSuccess(_finishResponse(attemptId: request.attemptId));
        },
      );

      await _pumpQuiz(tester, api: api, storage: storage);
      await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
      await tester.pumpAndSettle();

      expect(find.text('Quiz result'), findsNothing);
      expect(
        find.text("You don't have access to this quiz right now."),
        findsOneWidget,
      );
      expect(
        (await QuizAttemptStore(
          storage: storage,
        ).read(uid: _uid, quizId: _quizId))?.attemptId,
        'attempt-1',
      );

      await _disposeQuiz(tester);
      await _pumpQuiz(tester, api: api, storage: storage);

      expect(api.events, ['start', 'finish', 'status', 'finish']);
      expect(api.statusRequests, hasLength(1));
      expect(api.finishRequests, hasLength(2));
      expect(find.text('Quiz submitted'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNull,
      );

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'STATE_CONFLICT recovery status tries finishQuiz with the stored attempt id',
    (tester) async {
      final storage = MemoryQuizAttemptStorage();
      await _seedRecord(storage, attemptId: 'attempt-old');
      final api = FakeQuizApi(
        onStatus: (quizId, questionIndex) async =>
            const ApiFailure('STATE_CONFLICT', 'already terminal', 409),
        onFinish: (request) async =>
            ApiSuccess(_finishResponse(attemptId: request.attemptId)),
      );

      await _pumpQuiz(tester, api: api, storage: storage);

      expect(api.events, ['status', 'finish']);
      expect(api.finishRequests.single.attemptId, 'attempt-old');
      expect(api.startRequests, isEmpty);
      expect(find.text('Quiz submitted'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'offline recovery does not start a fresh attempt and retries status first',
    (tester) async {
      final storage = MemoryQuizAttemptStorage();
      await _seedRecord(storage, attemptId: 'attempt-old');
      var statusCalls = 0;
      final api = FakeQuizApi(
        onStatus: (quizId, questionIndex) async {
          statusCalls += 1;
          if (statusCalls == 1) {
            return const ApiFailure('NETWORK_ERROR', 'offline', 0);
          }
          return ApiSuccess(_statusResponse(attemptId: 'attempt-old'));
        },
        onStart: (request) async => ApiSuccess(_startResponse()),
      );

      await _pumpQuiz(tester, api: api, storage: storage);

      expect(api.startRequests, isEmpty);
      expect(api.statusRequests, hasLength(1));
      expect(find.text('Connection required'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('quiz-startup-retry-button')),
        findsOneWidget,
      );
      expect(
        (await QuizAttemptStore(
          storage: storage,
        ).read(uid: _uid, quizId: _quizId))?.attemptId,
        'attempt-old',
      );

      await tester.tap(find.byKey(const ValueKey('quiz-startup-retry-button')));
      await tester.pumpAndSettle();

      expect(api.events, ['status', 'status']);
      expect(api.startRequests, isEmpty);
      expect(find.text('Question 1 of 2'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets('startup offline shows connection-required and retries start', (
    tester,
  ) async {
    var startCalls = 0;
    final api = FakeQuizApi(
      onStart: (request) async {
        startCalls += 1;
        if (startCalls == 1) {
          return const ApiFailure('NETWORK_ERROR', 'offline', 0);
        }
        return ApiSuccess(_startResponse());
      },
    );
    final storage = MemoryQuizAttemptStorage();

    await _pumpQuiz(tester, api: api, storage: storage);

    expect(api.startRequests, hasLength(1));
    expect(find.text('Connection required'), findsOneWidget);
    expect(storage.values, isEmpty);

    await tester.tap(find.byKey(const ValueKey('quiz-startup-retry-button')));
    await tester.pumpAndSettle();

    expect(api.startRequests, hasLength(2));
    expect(api.startRequests.last.quizId, _quizId);
    expect(find.text('Question 1 of 2'), findsOneWidget);

    await _disposeQuiz(tester);
  });

  testWidgets(
    'Arabic locale renders RTL and localizes UNAUTHENTICATED without retry',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async =>
            const ApiFailure('UNAUTHENTICATED', 'sign in required', 401),
      );
      final storage = MemoryQuizAttemptStorage();
      final ar = lookupAppLocalizations(const Locale('ar'));

      await _pumpQuiz(
        tester,
        api: api,
        storage: storage,
        locale: const Locale('ar'),
      );

      expect(find.text(ar.quizErrorUnauthenticated), findsOneWidget);
      expect(
        find.byKey(const ValueKey('quiz-startup-retry-button')),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Directionality &&
              widget.textDirection == TextDirection.rtl,
        ),
        findsWidgets,
      );
      expect(storage.values, isEmpty);

      await _disposeQuiz(tester);
    },
  );

  testWidgets('localizes FORBIDDEN backend gate without retrying', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onStart: (request) async =>
          const ApiFailure('FORBIDDEN', 'not eligible', 403),
    );
    final storage = MemoryQuizAttemptStorage();

    await _pumpQuiz(tester, api: api, storage: storage);

    expect(
      find.text("You don't have access to this quiz right now."),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('quiz-startup-retry-button')),
      findsNothing,
    );
    expect(storage.values, isEmpty);

    await _disposeQuiz(tester);
  });

  testWidgets('blocks a missing quiz identifier before any API call', (
    tester,
  ) async {
    final api = FakeQuizApi();
    final storage = MemoryQuizAttemptStorage();

    await _pumpQuiz(tester, api: api, storage: storage, quizId: '   ');

    expect(api.events, isEmpty);
    expect(
      find.text("This quiz isn't available because its identifier is missing."),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('quiz-startup-retry-button')),
      findsNothing,
    );
    expect(storage.values, isEmpty);

    await _disposeQuiz(tester);
  });

  testWidgets(
    'back navigation protects unsaved answers and keeps recovery metadata',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
      );
      final storage = MemoryQuizAttemptStorage();

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const ValueKey('open-quiz'),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => QuizScreen(
                            quizId: _quizId,
                            quizType: QuizType.lesson,
                            assessmentApi: api,
                            attemptStore: QuizAttemptStore(storage: storage),
                            currentUid: () => _uid,
                            monotonicClock: () => Duration.zero,
                            wallClock: () => _baseTime,
                          ),
                        ),
                      );
                    },
                    child: const Text('Open quiz'),
                  ),
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-quiz')));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsOneWidget);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-back-button')));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved selection?'), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quiz-back-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(find.byType(QuizScreen), findsNothing);
      expect(find.byKey(const ValueKey('open-quiz')), findsOneWidget);
      final record = await QuizAttemptStore(storage: storage)
          .read(uid: _uid, quizId: _quizId);
      expect(record?.attemptId, 'attempt-1');

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'app resume refreshes active status and reconciles the acknowledged answer',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onStatus: (quizId, questionIndex) async => ApiSuccess(
          _statusResponse(questionIndex: 0, acknowledgedAnswer: _ack('b', 4)),
        ),
        onSave: (request) async => ApiSuccess(_saveResponse(request)),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);
      expect(api.statusRequests, isEmpty);

      await _resumeApp(tester);

      expect(api.statusRequests, hasLength(1));
      expect(api.statusRequests.single.questionIndex, '0');
      expect(find.text('Answer saved'), findsOneWidget);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(1));
      expect(api.saveRequests.single.expectedRevision, 4);
      expect(api.saveRequests.single.selectedOptionId, 'a');
      expect(find.text('Answer saved'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets('app resume verifies expiry with the server and finishes once', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onStart: (request) async => ApiSuccess(_startResponse()),
      onStatus: (quizId, questionIndex) async =>
          ApiSuccess(_statusResponse(status: 'expired')),
      onFinish: (request) async => ApiSuccess(
        _finishResponse(attemptId: request.attemptId, status: 'expired'),
      ),
    );
    final storage = MemoryQuizAttemptStorage();

    await _pumpQuiz(tester, api: api, storage: storage);
    await _resumeApp(tester);

    expect(api.events, ['start', 'status', 'finish']);
    expect(api.startRequests, hasLength(1));
    expect(api.finishRequests.single.attemptId, 'attempt-1');
    expect(find.text('Time expired'), findsOneWidget);
    expect(
      await QuizAttemptStore(storage: storage).read(uid: _uid, quizId: _quizId),
      isNull,
    );

    await _disposeQuiz(tester);
  });

  testWidgets(
    'app resume offline shows a retryable connection-required state',
    (tester) async {
      var statusCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onStatus: (quizId, questionIndex) async {
          statusCalls += 1;
          if (statusCalls == 1) {
            return const ApiFailure('NETWORK_ERROR', 'offline', 0);
          }
          return ApiSuccess(_statusResponse());
        },
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);
      await _resumeApp(tester);

      expect(api.startRequests, hasLength(1));
      expect(api.statusRequests, hasLength(1));
      expect(api.finishRequests, isEmpty);
      expect(find.text('Connection required'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('quiz-retry-sync-button')),
        findsOneWidget,
      );
      expect(
        await QuizAttemptStore(storage: storage)
            .read(uid: _uid, quizId: _quizId),
        isNotNull,
      );

      await tester.tap(find.byKey(const ValueKey('quiz-retry-sync-button')));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(2));
      expect(api.startRequests, hasLength(1));
      expect(find.text('Connection required'), findsNothing);
      expect(find.text('Select an answer, then save it.'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets('app resume re-anchors the timer from the response Date header', (
    tester,
  ) async {
    const questionJson = <String, dynamic>{
      'questionIndex': 0,
      'questionId': 'q-0',
      'type': 'mcq',
      'prompt': <String, dynamic>{'en': 'Question 0', 'ar': 'Question 0'},
      'options': <dynamic>[
        <String, dynamic>{
          'optionId': 'a',
          'text': <String, dynamic>{'en': 'Option a', 'ar': 'Option a'},
        },
        <String, dynamic>{
          'optionId': 'b',
          'text': <String, dynamic>{'en': 'Option b', 'ar': 'Option b'},
        },
      ],
    };
    var startCalls = 0;
    var statusCalls = 0;

    http.Response jsonResponse(Map<String, dynamic> data, DateTime date) {
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true, 'data': data}),
        200,
        headers: <String, String>{
          'content-type': 'application/json; charset=utf-8',
          'Date': HttpDate.format(date),
        },
      );
    }

    final httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/startQuiz')) {
        startCalls += 1;
        return jsonResponse(<String, dynamic>{
          'attemptId': 'attempt-1',
          'quizId': _quizId,
          'questionCount': 1,
          'startedAt': '2026-01-01T10:00:00.000Z',
          'deadlineAt': '2026-01-01T10:15:00.000Z',
          'status': 'active',
          'question': questionJson,
        }, DateTime.utc(2026, 1, 1, 10));
      }
      if (request.url.path.endsWith('/getQuizStatus')) {
        statusCalls += 1;
        return jsonResponse(<String, dynamic>{
          'attemptId': 'attempt-1',
          'quizId': _quizId,
          'status': 'active',
          'deadlineAt': '2026-01-01T10:15:00.000Z',
          'question': questionJson,
          'acknowledgedAnswer': null,
        }, DateTime.utc(2026, 1, 1, 10, 10));
      }
      throw StateError('Unexpected request ${request.url}');
    });
    final api = AssessmentApi(
      client: ApiClient(httpClient: ServerDateCapturingClient(httpClient)),
      tokenProvider: ({required bool forceRefresh}) async =>
          const ApiSuccess<String>('test-token'),
    );
    final storage = MemoryQuizAttemptStorage();
    var elapsed = Duration.zero;

    await _pumpQuiz(
      tester,
      api: api,
      storage: storage,
      monotonicClock: () => elapsed,
      wallClock: () => DateTime.utc(2030, 1, 1),
    );

    expect(startCalls, 1);
    expect(find.text('Time left: 15:00'), findsOneWidget);

    elapsed = const Duration(minutes: 5);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Time left: 10:00'), findsOneWidget);

    await _resumeApp(tester);

    expect(startCalls, 1);
    expect(statusCalls, 1);
    expect(find.text('Time left: 05:00'), findsOneWidget);

    elapsed += const Duration(minutes: 1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Time left: 04:00'), findsOneWidget);

    await _disposeQuiz(tester);
  });

  testWidgets(
    'non-retryable save failure hides retry and requires a new selection',
    (tester) async {
      var saveCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onSave: (request) async {
          saveCalls += 1;
          if (saveCalls == 1) {
            return const ApiFailure('FORBIDDEN', 'not eligible', 403);
          }
          return ApiSuccess(_saveResponse(request));
        },
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(1));
      expect(
        find.text("You don't have access to this quiz right now."),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('quiz-retry-save-button')),
        findsNothing,
      );
      expect(
        tester
            .widget<ElevatedButton>(
              find.byKey(const ValueKey('quiz-save-button')),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(_optionFinder('b'));
      await tester.pump();
      expect(
        find.text("You don't have access to this quiz right now."),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(2));
      expect(api.saveRequests.last.selectedOptionId, 'b');
      expect(
        api.saveRequests.last.idempotencyKey,
        isNot(api.saveRequests.first.idempotencyKey),
      );
      expect(find.text('Answer saved'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'malformed save response without Date does not re-anchor the existing timer from the wall clock',
    (tester) async {
      const questionJson = <String, dynamic>{
        'questionIndex': 0,
        'questionId': 'q-0',
        'type': 'mcq',
        'prompt': <String, dynamic>{'en': 'Question 0', 'ar': 'Question 0'},
        'options': <dynamic>[
          <String, dynamic>{
            'optionId': 'a',
            'text': <String, dynamic>{'en': 'Option a', 'ar': 'Option a'},
          },
          <String, dynamic>{
            'optionId': 'b',
            'text': <String, dynamic>{'en': 'Option b', 'ar': 'Option b'},
          },
        ],
      };
      http.Response jsonResponse(Map<String, dynamic> data, {DateTime? date}) {
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true, 'data': data}),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
            if (date != null) 'Date': HttpDate.format(date),
          },
        );
      }

      final httpClient = MockClient((request) async {
        if (request.url.path.endsWith('/startQuiz')) {
          return jsonResponse(<String, dynamic>{
            'attemptId': 'attempt-1',
            'quizId': _quizId,
            'questionCount': 1,
            'startedAt': '2026-01-01T10:00:00.000Z',
            'deadlineAt': '2026-01-01T10:15:00.000Z',
            'status': 'active',
            'question': questionJson,
          }, date: DateTime.utc(2026, 1, 1, 10));
        }
        if (request.url.path.endsWith('/saveQuizAnswer')) {
          // Valid 200 envelope that parses, but with an unexpected revision and
          // deliberately no Date header.
          return jsonResponse(<String, dynamic>{
            'attemptId': 'attempt-1',
            'questionId': 'q-0',
            'selectedOptionId': 'a',
            'answerRevision': 99,
            'savedAt': '2026-01-01T10:00:00.000Z',
          });
        }
        throw StateError('Unexpected request ${request.url}');
      });
      final api = AssessmentApi(
        client: ApiClient(httpClient: ServerDateCapturingClient(httpClient)),
        tokenProvider: ({required bool forceRefresh}) async =>
            const ApiSuccess<String>('test-token'),
      );
      final storage = MemoryQuizAttemptStorage();
      var elapsed = Duration.zero;
      var wallNow = DateTime.utc(2026, 1, 1, 10);

      await _pumpQuiz(
        tester,
        api: api,
        storage: storage,
        monotonicClock: () => elapsed,
        wallClock: () => wallNow,
      );

      expect(find.text('Time left: 15:00'), findsOneWidget);

      elapsed = const Duration(minutes: 5);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Time left: 10:00'), findsOneWidget);

      // If the error path used this local-clock fallback, the timer would be
      // re-anchored and jump to 00:30 remaining.
      wallNow = DateTime.utc(2026, 1, 1, 10, 14, 30);
      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('The server returned an unexpected response. Try again.'),
        findsOneWidget,
      );
      expect(find.text('Time left: 10:00'), findsOneWidget);

      elapsed = const Duration(minutes: 6);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Time left: 09:00'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'malformed save response with a valid server Date re-anchors the existing timer',
    (tester) async {
      const questionJson = <String, dynamic>{
        'questionIndex': 0,
        'questionId': 'q-0',
        'type': 'mcq',
        'prompt': <String, dynamic>{'en': 'Question 0', 'ar': 'Question 0'},
        'options': <dynamic>[
          <String, dynamic>{
            'optionId': 'a',
            'text': <String, dynamic>{'en': 'Option a', 'ar': 'Option a'},
          },
          <String, dynamic>{
            'optionId': 'b',
            'text': <String, dynamic>{'en': 'Option b', 'ar': 'Option b'},
          },
        ],
      };
      http.Response jsonResponse(Map<String, dynamic> data, {DateTime? date}) {
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true, 'data': data}),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
            if (date != null) 'Date': HttpDate.format(date),
          },
        );
      }

      final httpClient = MockClient((request) async {
        if (request.url.path.endsWith('/startQuiz')) {
          return jsonResponse(<String, dynamic>{
            'attemptId': 'attempt-1',
            'quizId': _quizId,
            'questionCount': 1,
            'startedAt': '2026-01-01T10:00:00.000Z',
            'deadlineAt': '2026-01-01T10:15:00.000Z',
            'status': 'active',
            'question': questionJson,
          }, date: DateTime.utc(2026, 1, 1, 10));
        }
        if (request.url.path.endsWith('/saveQuizAnswer')) {
          return jsonResponse(<String, dynamic>{
            'attemptId': 'attempt-1',
            'questionId': 'q-0',
            'selectedOptionId': 'a',
            'answerRevision': 99,
            'savedAt': '2026-01-01T10:00:00.000Z',
          }, date: DateTime.utc(2026, 1, 1, 10, 6));
        }
        throw StateError('Unexpected request ${request.url}');
      });
      final api = AssessmentApi(
        client: ApiClient(httpClient: ServerDateCapturingClient(httpClient)),
        tokenProvider: ({required bool forceRefresh}) async =>
            const ApiSuccess<String>('test-token'),
      );
      final storage = MemoryQuizAttemptStorage();
      var elapsed = Duration.zero;

      await _pumpQuiz(
        tester,
        api: api,
        storage: storage,
        monotonicClock: () => elapsed,
        wallClock: () => DateTime.utc(2030, 1, 1),
      );

      elapsed = const Duration(minutes: 5);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Time left: 10:00'), findsOneWidget);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('The server returned an unexpected response. Try again.'),
        findsOneWidget,
      );
      // The valid server Date (10:06) re-anchors the timer to 9 minutes left.
      expect(find.text('Time left: 09:00'), findsOneWidget);

      elapsed += const Duration(minutes: 1);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Time left: 08:00'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'expiry verification waits for an in-flight navigation status before finishing',
    (tester) async {
      var elapsed = Duration.zero;
      final navigationGate = Completer<ApiResult<models.QuizStatusResponse>>();
      var navigationCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(
          _startResponse(deadlineAt: _baseTime.add(const Duration(seconds: 5))),
        ),
        onStatus: (quizId, questionIndex) {
          if (questionIndex == '1' && navigationCalls == 0) {
            navigationCalls += 1;
            return navigationGate.future;
          }
          return Future<ApiResult<models.QuizStatusResponse>>.value(
            ApiSuccess(
              _statusResponse(
                status: 'expired',
                questionIndex: 1,
                deadlineAt: _baseTime.add(const Duration(seconds: 5)),
              ),
            ),
          );
        },
        onFinish: (request) async => ApiSuccess(
          _finishResponse(attemptId: request.attemptId, status: 'expired'),
        ),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(
        tester,
        api: api,
        storage: storage,
        monotonicClock: () => elapsed,
      );

      await tester.tap(find.byKey(const ValueKey('quiz-next-button')));
      await tester.pump();
      expect(api.statusRequests, hasLength(1));
      expect(api.statusRequests.single.questionIndex, '1');

      elapsed = const Duration(seconds: 6);
      await tester.pump(const Duration(milliseconds: 500));

      // Timer expiry must not start an overlapping status request while the
      // navigation status call is still in flight.
      expect(api.statusRequests, hasLength(1));
      expect(api.finishRequests, isEmpty);

      navigationGate.complete(
        ApiSuccess(
          _statusResponse(
            questionIndex: 1,
            deadlineAt: _baseTime.add(const Duration(seconds: 5)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(2));
      expect(api.statusRequests.last.questionIndex, '1');
      expect(api.finishRequests, hasLength(1));
      expect(api.events, ['start', 'status', 'status', 'finish']);
      expect(find.text('Time expired'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'stale conflict-refresh status cannot overwrite a newer navigation state',
    (tester) async {
      final oldRefresh = Completer<ApiResult<models.QuizStatusResponse>>();
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onSave: (request) async =>
            const ApiFailure('ANSWER_REVISION_CONFLICT', 'stale', 409),
        onStatus: (quizId, questionIndex) {
          if (questionIndex == '0') {
            return oldRefresh.future;
          }
          return Future<ApiResult<models.QuizStatusResponse>>.value(
            ApiSuccess(_statusResponse(questionIndex: 1)),
          );
        },
        onFinish: (request) async =>
            ApiSuccess(_finishResponse(attemptId: request.attemptId)),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();
      expect(api.statusRequests, hasLength(1));

      await tester.tap(find.byKey(const ValueKey('quiz-next-button')));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved selection?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(2));
      expect(api.statusRequests.last.questionIndex, '1');
      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('Answer saved'), findsNothing);

      // The older refresh response would move back to question 0 with an
      // acknowledgement if it were allowed to apply.
      oldRefresh.complete(
        ApiSuccess(
          _statusResponse(questionIndex: 0, acknowledgedAnswer: _ack('b', 9)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('Question 1 of 2'), findsNothing);
      expect(find.text('Answer saved'), findsNothing);
      expect(api.finishRequests, isEmpty);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'stale conflict-refresh status cannot overwrite a newer saved acknowledgement',
    (tester) async {
      final oldRefresh = Completer<ApiResult<models.QuizStatusResponse>>();
      var saveCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onSave: (request) async {
          saveCalls += 1;
          if (saveCalls == 1) {
            return const ApiFailure('ANSWER_REVISION_CONFLICT', 'stale', 409);
          }
          return ApiSuccess(_saveResponse(request));
        },
        onStatus: (quizId, questionIndex) => oldRefresh.future,
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();
      expect(api.statusRequests, hasLength(1));

      await tester.tap(_optionFinder('b'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();
      expect(api.saveRequests, hasLength(2));
      expect(find.text('Answer saved'), findsOneWidget);

      // The stale status snapshot has no acknowledgement; it must not erase the
      // newer save result.
      oldRefresh.complete(ApiSuccess(_statusResponse(questionIndex: 0)));
      await tester.pumpAndSettle();

      expect(find.text('Answer saved'), findsOneWidget);
      expect(find.text('Select an answer, then save it.'), findsNothing);
      expect(api.finishRequests, isEmpty);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'closes an internally created HTTP client once and leaves an injected client untouched',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ownedClient = _CloseTrackingHttpClient();
      var factoryCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: QuizScreen(
            quizId: _quizId,
            quizType: QuizType.lesson,
            attemptStore: QuizAttemptStore(storage: MemoryQuizAttemptStorage()),
            currentUid: () => null,
            httpClientFactory: () {
              factoryCalls += 1;
              return ownedClient;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(factoryCalls, 1);
      expect(ownedClient.closeCalls, 0);

      await _disposeQuiz(tester);
      expect(ownedClient.closeCalls, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(ownedClient.closeCalls, 1);

      final sharedClient = _CloseTrackingHttpClient();
      final injectedApi = AssessmentApi(
        client: ApiClient(httpClient: ServerDateCapturingClient(sharedClient)),
        tokenProvider: ({required bool forceRefresh}) async =>
            const ApiFailure('UNAUTHENTICATED', 'No user', 401),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: QuizScreen(
            quizId: _quizId,
            quizType: QuizType.lesson,
            assessmentApi: injectedApi,
            attemptStore: QuizAttemptStore(storage: MemoryQuizAttemptStorage()),
            currentUid: () => null,
            httpClientFactory: () {
              factoryCalls += 1;
              return _CloseTrackingHttpClient();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(factoryCalls, 1);
      await _disposeQuiz(tester);
      expect(sharedClient.closeCalls, 0);
    },
  );

  testWidgets(
    'non-retryable finish failure offers status refresh and preserves the finish key',
    (tester) async {
      var finishCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onStatus: (quizId, questionIndex) async =>
            ApiSuccess(_statusResponse(questionIndex: 0)),
        onFinish: (request) async {
          finishCalls += 1;
          if (finishCalls == 1) {
            return const ApiFailure('FORBIDDEN', 'not eligible', 403);
          }
          return ApiSuccess(_finishResponse(attemptId: request.attemptId));
        },
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
      await tester.pumpAndSettle();

      expect(api.finishRequests, hasLength(1));
      final firstFinish = api.finishRequests.single;
      expect(
        find.text("You don't have access to this quiz right now."),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('quiz-retry-finish-button')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('quiz-refresh-finish-button')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ElevatedButton>(
              find.byKey(const ValueKey('quiz-finish-button')),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(
        find.byKey(const ValueKey('quiz-refresh-finish-button')),
      );
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(1));
      expect(api.finishRequests, hasLength(1));
      expect(
        find.text("You don't have access to this quiz right now."),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('quiz-refresh-finish-button')),
        findsNothing,
      );
      expect(
        tester
            .widget<ElevatedButton>(
              find.byKey(const ValueKey('quiz-finish-button')),
            )
            .onPressed,
        isNotNull,
      );

      await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
      await tester.pumpAndSettle();

      expect(api.finishRequests, hasLength(2));
      expect(api.finishRequests.last.attemptId, firstFinish.attemptId);
      expect(
        api.finishRequests.last.idempotencyKey,
        firstFinish.idempotencyKey,
      );
      expect(find.text('Quiz submitted'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'non-retryable sync failure is not auto-retried on resume and can refresh status',
    (tester) async {
      var statusCalls = 0;
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onStatus: (quizId, questionIndex) async {
          statusCalls += 1;
          if (statusCalls == 1) {
            return const ApiFailure('FORBIDDEN', 'not eligible', 403);
          }
          return ApiSuccess(_statusResponse());
        },
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await _resumeApp(tester);
      expect(api.statusRequests, hasLength(1));
      expect(
        find.text("You don't have access to this quiz right now."),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('quiz-retry-sync-button')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('quiz-refresh-sync-button')),
        findsOneWidget,
      );

      await _resumeApp(tester);
      expect(api.statusRequests, hasLength(1));

      await tester.tap(find.byKey(const ValueKey('quiz-refresh-sync-button')));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(2));
      expect(
        find.text("You don't have access to this quiz right now."),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('quiz-refresh-sync-button')),
        findsNothing,
      );
      expect(find.text('Select an answer, then save it.'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );

  testWidgets(
    'non-retryable save failure can refresh authoritative status and clears the banner',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onSave: (request) async =>
            const ApiFailure('FORBIDDEN', 'not eligible', 403),
        onStatus: (quizId, questionIndex) async => ApiSuccess(
          _statusResponse(questionIndex: 0, acknowledgedAnswer: _ack('b', 2)),
        ),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuiz(tester, api: api, storage: storage);

      await tester.tap(_optionFinder('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quiz-save-button')));
      await tester.pumpAndSettle();

      expect(api.saveRequests, hasLength(1));
      expect(
        find.text("You don't have access to this quiz right now."),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('quiz-retry-save-button')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('quiz-refresh-save-button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('quiz-refresh-save-button')));
      await tester.pumpAndSettle();

      expect(api.statusRequests, hasLength(1));
      expect(api.saveRequests, hasLength(1));
      expect(
        find.text("You don't have access to this quiz right now."),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('quiz-refresh-save-button')),
        findsNothing,
      );
      expect(find.text('Answer saved'), findsOneWidget);

      await _disposeQuiz(tester);
    },
  );
}
