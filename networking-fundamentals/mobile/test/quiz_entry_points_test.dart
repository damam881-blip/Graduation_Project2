import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart'
    as models;
import 'package:networking_fundamentals/features/auth/courses/course_detail_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/lesson_reader_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/quiz_attempt_store.dart';
import 'package:networking_fundamentals/features/auth/courses/quiz_screen.dart';
import 'package:networking_fundamentals/features/content/data/content_source.dart';
import 'package:networking_fundamentals/features/content/domain/content_models.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'support/content_fakes.dart';
import 'support/quiz_fakes.dart';

const _learnerUid = 'uid-learner-01';
final _baseTime = DateTime.utc(2026, 1, 1, 10);

const _course = CourseSummary(
  courseId: 'course-01',
  order: 1,
  title: LocalizedText(en: 'Network foundations', ar: 'أساسيات الشبكات'),
  description: LocalizedText(en: 'Start here', ar: 'ابدأ هنا'),
  estimatedMinutes: 60,
  lessonCount: 2,
  finalQuizId: null,
  contentVersion: kTestVersion,
);

const _lesson = LessonSummary(
  lessonId: 'lesson-01-01',
  order: 1,
  title: LocalizedText(en: 'Network basics', ar: 'أساسيات الشبكات'),
  summary: LocalizedText(en: 'Basics', ar: 'الأساسيات'),
  estimatedMinutes: 15,
  contentVersion: kTestVersion,
);

models.QuizQuestion _question() {
  return const models.QuizQuestion(
    questionIndex: 0,
    questionId: 'q-0',
    type: 'mcq',
    prompt: models.LocalizedText(en: 'Question 0', ar: 'سؤال 0'),
    options: <models.QuizOption>[
      models.QuizOption(
        optionId: 'a',
        text: models.LocalizedText(en: 'Option a', ar: 'خيار a'),
      ),
      models.QuizOption(
        optionId: 'b',
        text: models.LocalizedText(en: 'Option b', ar: 'خيار b'),
      ),
    ],
  );
}

models.QuizStartResponse _startResponse(String quizId) {
  return models.QuizStartResponse(
    attemptId: 'attempt-1',
    quizId: quizId,
    questionCount: 1,
    startedAt: _baseTime,
    deadlineAt: _baseTime.add(const Duration(minutes: 15)),
    status: 'active',
    question: _question(),
  );
}

Future<void> _pumpLessonReader(
  WidgetTester tester, {
  required FakeQuizApi api,
  required MemoryQuizAttemptStorage storage,
  String? contentQuizId,
  String? summaryQuizId,
}) async {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final source = FakeContentSource();
  source.lessons['course-01/lesson-01-01'] = ContentDocument(
    id: 'lesson-01-01',
    data: lessonContentData(
      order: 1,
      titleEn: 'Network basics',
      titleAr: 'أساسيات الشبكات',
      sections: <Map<String, dynamic>>[
        <String, dynamic>{
          'sectionId': 'sec-01',
          'order': 1,
          'type': 'text',
          'text': <String, dynamic>{'en': 'Lesson body', 'ar': 'نص الدرس'},
        },
      ],
      quizId: contentQuizId,
    ),
  );

  final lesson = LessonSummary(
    lessonId: _lesson.lessonId,
    order: _lesson.order,
    title: _lesson.title,
    summary: _lesson.summary,
    estimatedMinutes: _lesson.estimatedMinutes,
    contentVersion: _lesson.contentVersion,
    quizId: summaryQuizId,
  );

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LessonReaderScreen(
        course: _course,
        lesson: lesson,
        repository: testRepository(source),
        assessmentApi: api,
        quizAttemptStore: QuizAttemptStore(storage: storage),
        quizCurrentUid: () => _learnerUid,
        quizMonotonicClock: () => Duration.zero,
        quizWallClock: () => _baseTime,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpCourseDetail(
  WidgetTester tester, {
  required String? finalQuizId,
  required FakeQuizApi api,
  required MemoryQuizAttemptStorage storage,
}) async {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final source = FakeContentSource();
  source.lessonLists['course-01'] = <ContentDocument>[
    ContentDocument(
      id: 'lesson-01-01',
      data: lessonSummaryData(
        order: 1,
        titleEn: 'First lesson',
        titleAr: 'الدرس الأول',
      ),
    ),
  ];
  final course = CourseSummary.fromDocument(
    'course-01',
    courseData(
      order: 1,
      titleEn: 'Network foundations',
      titleAr: 'أساسيات الشبكات',
      finalQuizId: finalQuizId,
    ),
  );

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CourseDetailScreen(
        course: course,
        repository: testRepository(source),
        assessmentApi: api,
        quizAttemptStore: QuizAttemptStore(storage: storage),
        quizCurrentUid: () => _learnerUid,
        quizMonotonicClock: () => Duration.zero,
        quizWallClock: () => _baseTime,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  test('lesson summary and content expose backend quizId fields', () {
    final summary = LessonSummary.fromDocument('lesson-x', <String, dynamic>{
      'title': {'en': 'Lesson', 'ar': 'درس'},
      'summary': {'en': 'Summary', 'ar': 'ملخص'},
      'order': 1,
      'quizId': 'quiz-from-summary',
    });
    final content = LessonContent.fromDocument('lesson-x', <String, dynamic>{
      'courseId': 'course-01',
      'order': 1,
      'title': {'en': 'Lesson', 'ar': 'درس'},
      'summary': {'en': 'Summary', 'ar': 'ملخص'},
      'sections': <dynamic>[],
      'quizId': 'quiz-from-content',
    });

    expect(summary.quizId, 'quiz-from-summary');
    expect(content.quizId, 'quiz-from-content');
  });

  testWidgets(
    'lesson reader opens the quiz from the parsed lesson quizId field',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse(request.quizId)),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpLessonReader(
        tester,
        api: api,
        storage: storage,
        contentQuizId: 'quiz-from-backend-doc',
      );

      final button = find.byKey(const ValueKey('lesson-quiz-start-button'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.byType(QuizScreen), findsOneWidget);
      final screen = tester.widget<QuizScreen>(find.byType(QuizScreen));
      expect(screen.quizId, 'quiz-from-backend-doc');
      expect(screen.quizType, QuizType.lesson);
      expect(api.startRequests, hasLength(1));
      expect(api.startRequests.single.quizId, 'quiz-from-backend-doc');
      expect(find.text('Question 0'), findsOneWidget);

      await _dispose(tester);
    },
  );

  testWidgets(
    'lesson reader falls back to the summary quizId when content omits it',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async => ApiSuccess(_startResponse(request.quizId)),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpLessonReader(
        tester,
        api: api,
        storage: storage,
        contentQuizId: null,
        summaryQuizId: 'quiz-from-summary-doc',
      );

      final button = find.byKey(const ValueKey('lesson-quiz-start-button'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(
        tester.widget<QuizScreen>(find.byType(QuizScreen)).quizId,
        'quiz-from-summary-doc',
      );
      expect(api.startRequests.single.quizId, 'quiz-from-summary-doc');

      await _dispose(tester);
    },
  );

  testWidgets('lesson reader blocks a blank quizId without navigating', (
    tester,
  ) async {
    final api = FakeQuizApi();
    final storage = MemoryQuizAttemptStorage();

    await _pumpLessonReader(
      tester,
      api: api,
      storage: storage,
      contentQuizId: '   ',
      summaryQuizId: '',
    );

    final button = find.byKey(const ValueKey('lesson-quiz-start-button'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(tester.widget<ElevatedButton>(button).onPressed, isNull);
    expect(
      find.text("This quiz isn't available because its identifier is missing."),
      findsOneWidget,
    );

    await tester.tap(button, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(QuizScreen), findsNothing);
    expect(api.events, isEmpty);

    await _dispose(tester);
  });

  testWidgets(
    'lesson quiz entry is gated by the backend UNAUTHENTICATED result',
    (tester) async {
      final api = FakeQuizApi(
        onStart: (request) async =>
            const ApiFailure('UNAUTHENTICATED', 'sign in required', 401),
      );
      final storage = MemoryQuizAttemptStorage();

      await _pumpLessonReader(
        tester,
        api: api,
        storage: storage,
        contentQuizId: 'lesson-quiz-1',
      );

      final button = find.byKey(const ValueKey('lesson-quiz-start-button'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.byType(QuizScreen), findsOneWidget);
      expect(find.text('Sign in to take a quiz.'), findsOneWidget);
      expect(api.startRequests, hasLength(1));

      await _dispose(tester);
    },
  );

  testWidgets('course detail opens the final quiz from finalQuizId', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onStart: (request) async => ApiSuccess(_startResponse(request.quizId)),
    );
    final storage = MemoryQuizAttemptStorage();

    await _pumpCourseDetail(
      tester,
      finalQuizId: 'final-quiz-42',
      api: api,
      storage: storage,
    );

    final button = find.byKey(const ValueKey('course-final-quiz-button'));
    expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.byType(QuizScreen), findsOneWidget);
    final screen = tester.widget<QuizScreen>(find.byType(QuizScreen));
    expect(screen.quizId, 'final-quiz-42');
    expect(screen.quizType, QuizType.finalQuiz);
    expect(api.startRequests, hasLength(1));
    expect(api.startRequests.single.quizId, 'final-quiz-42');

    await _dispose(tester);
  });

  testWidgets('course detail blocks missing or blank finalQuizId', (
    tester,
  ) async {
    for (final finalQuizId in <String?>[null, '   ']) {
      final api = FakeQuizApi();
      final storage = MemoryQuizAttemptStorage();

      await _pumpCourseDetail(
        tester,
        finalQuizId: finalQuizId,
        api: api,
        storage: storage,
      );

      final button = find.byKey(const ValueKey('course-final-quiz-button'));
      expect(tester.widget<ElevatedButton>(button).onPressed, isNull);
      expect(
        find.text(
          "This quiz isn't available because its identifier is missing.",
        ),
        findsOneWidget,
      );
      await tester.tap(button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsNothing);
      expect(api.events, isEmpty);

      await _dispose(tester);
    }
  });
}
