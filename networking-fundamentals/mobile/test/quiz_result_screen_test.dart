import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart'
    as models;
import 'package:networking_fundamentals/features/auth/courses/quiz_attempt_store.dart';
import 'package:networking_fundamentals/features/auth/courses/quiz_result_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/quiz_screen.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'support/quiz_fakes.dart';

const String _quizId = 'quiz-lesson-1';
const String _uid = 'uid-learner';

final DateTime _baseTime = DateTime(2026, 1, 1, 10);
final DateTime _deadlineAt = DateTime(2026, 1, 1, 10, 15);

models.QuizOption _option(String id) {
  return models.QuizOption(
    optionId: id,
    text: models.LocalizedText(en: 'Option $id', ar: 'خيار $id'),
  );
}

models.QuizQuestion _question({int index = 0}) {
  return models.QuizQuestion(
    questionIndex: index,
    questionId: 'q-$index',
    type: 'mcq',
    prompt: models.LocalizedText(en: 'Question $index', ar: 'سؤال $index'),
    options: <models.QuizOption>[_option('a'), _option('b')],
  );
}

models.QuizStartResponse _startResponse({
  String attemptId = 'attempt-1',
  int questionCount = 2,
}) {
  return models.QuizStartResponse(
    attemptId: attemptId,
    quizId: _quizId,
    questionCount: questionCount,
    startedAt: _baseTime,
    deadlineAt: _deadlineAt,
    status: 'active',
    question: _question(),
  );
}

models.FinishQuizResponse _resultResponse({
  String attemptId = 'attempt-1',
  String status = 'finalized',
  int correctCount = 8,
  int questionCount = 10,
  int scorePercent = 80,
  bool passed = true,
  DateTime? finalizedAt,
  List<models.ReviewItem>? review,
}) {
  return models.FinishQuizResponse(
    attemptId: attemptId,
    quizId: _quizId,
    status: status,
    correctCount: correctCount,
    questionCount: questionCount,
    scorePercent: scorePercent,
    passed: passed,
    finalizedAt: finalizedAt ?? _baseTime,
    review:
        review ??
        const <models.ReviewItem>[
          models.ReviewItem(
            questionId: 'q-1',
            selectedOptionId: 'b',
            correctOptionId: 'b',
            isCorrect: true,
            explanation: models.LocalizedText(
              en: 'Because B is correct.',
              ar: 'لأن ب هي الصحيحة.',
            ),
          ),
        ],
  );
}

Future<void> _pumpResult(
  WidgetTester tester,
  models.FinishQuizResponse response, {
  Locale locale = const Locale('en'),
  String? quizTitle,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: QuizResultScreen(response: response, quizTitle: quizTitle),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpQuizLauncher(
  WidgetTester tester, {
  required FakeQuizApi api,
  required MemoryQuizAttemptStorage storage,
  List<models.FinishQuizResponse>? finished,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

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
                        quizTitle: 'Test quiz',
                        assessmentApi: api,
                        attemptStore: QuizAttemptStore(storage: storage),
                        currentUid: () => _uid,
                        monotonicClock: () => Duration.zero,
                        wallClock: () => _baseTime,
                        onFinished: finished?.add,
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
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const ValueKey('open-quiz')));
  await tester.pumpAndSettle();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  testWidgets('renders a passed server result with score and review content', (
    tester,
  ) async {
    final response = _resultResponse(
      finalizedAt: DateTime(2026, 1, 1, 10, 30),
    );
    await _pumpResult(tester, response, quizTitle: 'Test quiz');

    expect(find.byType(QuizResultScreen), findsOneWidget);
    expect(find.text('Quiz result'), findsOneWidget);
    expect(find.text('Test quiz'), findsOneWidget);
    expect(find.text('Quiz submitted'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('8 of 10 correct'), findsOneWidget);
    expect(find.text('Passed'), findsOneWidget);
    expect(find.text('Not passed'), findsNothing);

    final context = tester.element(find.byType(QuizResultScreen));
    final material = MaterialLocalizations.of(context);
    final finalizedAt = response.finalizedAt.toLocal();
    final expectedDate = material.formatMediumDate(finalizedAt);
    final expectedTime = material.formatTimeOfDay(
      TimeOfDay.fromDateTime(finalizedAt),
    );
    expect(
      find.text('Finalized at: $expectedDate · $expectedTime'),
      findsOneWidget,
    );

    expect(find.text('Answer review'), findsOneWidget);
    expect(find.text('Question 1'), findsOneWidget);
    expect(find.text('q-1'), findsOneWidget);
    expect(find.text('Correct'), findsOneWidget);
    expect(find.text('Incorrect'), findsNothing);
    expect(find.text('Your answer'), findsOneWidget);
    expect(find.text('Correct answer'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('quiz-result-selected-answer-0')),
        matching: find.text('b'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('quiz-result-correct-answer-0')),
        matching: find.text('b'),
      ),
      findsOneWidget,
    );
    expect(find.text('Because B is correct.'), findsOneWidget);
    expect(find.text('لأن ب هي الصحيحة.'), findsNothing);
    expect(find.byKey(const ValueKey('quiz-result-explanation-0')), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets(
    'renders a failed server result and never infers pass/fail from percentage',
    (tester) async {
      final response = _resultResponse(
        correctCount: 9,
        questionCount: 10,
        scorePercent: 90,
        passed: false,
        review: const <models.ReviewItem>[
          models.ReviewItem(
            questionId: 'q-2',
            selectedOptionId: 'a',
            correctOptionId: 'b',
            isCorrect: false,
            explanation: models.LocalizedText(
              en: 'The correct choice is B.',
              ar: 'الخيار الصحيح هو ب.',
            ),
          ),
        ],
      );
      await _pumpResult(tester, response);

      expect(find.text('90%'), findsOneWidget);
      expect(find.text('9 of 10 correct'), findsOneWidget);
      expect(find.text('Not passed'), findsOneWidget);
      expect(find.text('Passed'), findsNothing);
      expect(find.text('Incorrect'), findsOneWidget);
      expect(find.text('Correct'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('quiz-result-selected-answer-0')),
          matching: find.text('a'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('quiz-result-correct-answer-0')),
          matching: find.text('b'),
        ),
        findsOneWidget,
      );
      expect(find.text('The correct choice is B.'), findsOneWidget);

      await _dispose(tester);
    },
  );

  testWidgets('does not override a server passed flag with a low percentage', (
    tester,
  ) async {
    await _pumpResult(
      tester,
      _resultResponse(
        correctCount: 1,
        questionCount: 10,
        scorePercent: 10,
        passed: true,
      ),
    );

    expect(find.text('10%'), findsOneWidget);
    expect(find.text('1 of 10 correct'), findsOneWidget);
    expect(find.text('Passed'), findsOneWidget);
    expect(find.text('Not passed'), findsNothing);

    await _dispose(tester);
  });

  testWidgets(
    'renders every review item and handles unanswered and blank explanation safely',
    (tester) async {
      final response = _resultResponse(
        correctCount: 0,
        questionCount: 2,
        scorePercent: 0,
        passed: false,
        review: const <models.ReviewItem>[
          models.ReviewItem(
            questionId: 'q-10',
            selectedOptionId: 'a',
            correctOptionId: 'b',
            isCorrect: false,
            explanation: models.LocalizedText(
              en: 'First explanation',
              ar: 'التفسير الأول',
            ),
          ),
          models.ReviewItem(
            questionId: 'q-11',
            selectedOptionId: null,
            correctOptionId: 'c',
            isCorrect: false,
            explanation: models.LocalizedText(en: '   ', ar: ''),
          ),
        ],
      );
      await _pumpResult(tester, response);

      expect(find.byKey(const ValueKey('quiz-result-review-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('quiz-result-review-1')), findsOneWidget);
      expect(find.text('Question 1'), findsOneWidget);
      expect(find.text('Question 2'), findsOneWidget);
      expect(find.text('q-10'), findsOneWidget);
      expect(find.text('q-11'), findsOneWidget);
      expect(find.text('Not answered'), findsOneWidget);
      expect(find.text('First explanation'), findsOneWidget);
      expect(find.text('No explanation available.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('quiz-result-correct-answer-1')),
          matching: find.text('c'),
        ),
        findsOneWidget,
      );
      expect(find.text('Incorrect'), findsNWidgets(2));

      await _dispose(tester);
    },
  );

  testWidgets('renders empty review and expired status safely', (tester) async {
    await _pumpResult(
      tester,
      _resultResponse(
        status: 'expired',
        correctCount: 0,
        questionCount: 2,
        scorePercent: 0,
        passed: false,
        review: const <models.ReviewItem>[],
      ),
    );

    expect(find.text('Time expired'), findsOneWidget);
    expect(find.text('No review items were returned.'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('0 of 2 correct'), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('supports Arabic localization, RTL, and Arabic explanations', (
    tester,
  ) async {
    final ar = lookupAppLocalizations(const Locale('ar'));
    await _pumpResult(
      tester,
      _resultResponse(
        correctCount: 1,
        questionCount: 2,
        scorePercent: 50,
        passed: false,
        review: const <models.ReviewItem>[
          models.ReviewItem(
            questionId: 'q-2',
            selectedOptionId: 'a',
            correctOptionId: 'b',
            isCorrect: false,
            explanation: models.LocalizedText(
              en: 'English explanation',
              ar: 'التفسير العربي',
            ),
          ),
        ],
      ),
      locale: const Locale('ar'),
    );

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Directionality && widget.textDirection == TextDirection.rtl,
      ),
      findsWidgets,
    );
    expect(find.text(ar.quizResultTitle), findsOneWidget);
    expect(find.text(ar.quizResultFailed), findsOneWidget);
    expect(find.text(ar.quizResultPassed), findsNothing);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text(ar.quizResultCorrectCount(1, 2)), findsOneWidget);
    expect(find.text(ar.quizResultFinalizedAt), findsNothing);
    expect(find.textContaining(ar.quizResultFinalizedAt), findsOneWidget);
    expect(find.text(ar.quizResultReviewTitle), findsOneWidget);
    expect(find.text(ar.quizResultQuestionLabel(1)), findsOneWidget);
    expect(find.text(ar.quizResultYourAnswer), findsOneWidget);
    expect(find.text(ar.quizResultCorrectAnswer), findsOneWidget);
    expect(find.text(ar.quizResultIncorrect), findsOneWidget);
    expect(find.text(ar.quizResultExplanation), findsOneWidget);
    expect(find.text('التفسير العربي'), findsOneWidget);
    expect(find.text('English explanation'), findsNothing);

    await _dispose(tester);
  });

  testWidgets(
    'navigates from successful quiz completion to the result screen',
    (tester) async {
      final finished = <models.FinishQuizResponse>[];
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onFinish: (request) async => ApiSuccess(
          _resultResponse(
            attemptId: request.attemptId,
            correctCount: 2,
            questionCount: 2,
            scorePercent: 100,
            passed: true,
          ),
        ),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuizLauncher(
        tester,
        api: api,
        storage: storage,
        finished: finished,
      );
      expect(find.byType(QuizScreen), findsOneWidget);
      expect(find.byType(QuizResultScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
      await tester.pumpAndSettle();

      expect(api.startRequests, hasLength(1));
      expect(api.finishRequests, hasLength(1));
      expect(finished, hasLength(1));
      expect(find.byType(QuizResultScreen), findsOneWidget);
      expect(find.text('Quiz result'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('2 of 2 correct'), findsOneWidget);
      expect(find.text('Passed'), findsOneWidget);
      expect(find.text('Because B is correct.'), findsOneWidget);

      await _dispose(tester);
    },
  );

  testWidgets(
    'back from the result returns to the caller without restarting or resubmitting',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse()),
        onFinish: (request) async => ApiSuccess(
          _resultResponse(
            attemptId: request.attemptId,
            correctCount: 1,
            questionCount: 2,
            scorePercent: 50,
            passed: false,
          ),
        ),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpQuizLauncher(tester, api: api, storage: storage);
      await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
      await tester.pumpAndSettle();
      expect(find.byType(QuizResultScreen), findsOneWidget);
      expect(
        await QuizAttemptStore(storage: storage).read(
          uid: _uid,
          quizId: _quizId,
        ),
        isNull,
      );

      await tester.tap(find.byKey(const ValueKey('quiz-result-back-button')));
      await tester.pumpAndSettle();

      expect(find.byType(QuizResultScreen), findsNothing);
      expect(find.byType(QuizScreen), findsNothing);
      expect(find.byKey(const ValueKey('open-quiz')), findsOneWidget);
      expect(api.startRequests, hasLength(1));
      expect(api.finishRequests, hasLength(1));
      expect(api.statusRequests, isEmpty);
      expect(api.saveRequests, isEmpty);

      await tester.pump(const Duration(seconds: 2));
      expect(api.startRequests, hasLength(1));
      expect(api.finishRequests, hasLength(1));

      await _dispose(tester);
    },
  );

  testWidgets('failed finish does not navigate to a fabricated result', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onStart: (request) async => ApiSuccess(_startResponse()),
      onFinish: (request) async =>
          const ApiFailure('FORBIDDEN', 'not eligible', 403),
    );
    final storage = MemoryQuizAttemptStorage();

    await _pumpQuizLauncher(tester, api: api, storage: storage);
    await tester.tap(find.byKey(const ValueKey('quiz-finish-button')));
    await tester.pumpAndSettle();

    expect(find.byType(QuizResultScreen), findsNothing);
    expect(find.text('Quiz result'), findsNothing);
    expect(find.textContaining('%'), findsNothing);
    expect(find.text("You don't have access to this quiz right now."), findsOneWidget);
    expect(api.finishRequests, hasLength(1));
    expect(find.byKey(const ValueKey('quiz-finish-button')), findsOneWidget);

    await _dispose(tester);
  });
}
