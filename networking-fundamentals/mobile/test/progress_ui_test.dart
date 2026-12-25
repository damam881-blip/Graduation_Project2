import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart'
    as models;
import 'package:networking_fundamentals/features/auth/courses/course_detail_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/learning_path_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/progress_views.dart';
import 'package:networking_fundamentals/features/content/data/content_source.dart';
import 'package:networking_fundamentals/features/content/domain/content_models.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'support/content_fakes.dart';
import 'support/quiz_fakes.dart';

final _updatedAt = DateTime.utc(2026, 1, 1, 10);

FakeContentSource _catalogSource() {
  final source = FakeContentSource();
  source.courseDocs = [
    ContentDocument(
      id: 'course-01',
      data: courseData(
        order: 1,
        titleEn: 'Network foundations',
        titleAr: 'أساسيات الشبكات',
        finalQuizId: 'final-quiz-01',
      ),
    ),
    ContentDocument(
      id: 'course-02',
      data: courseData(
        order: 2,
        titleEn: 'IPv4 & subnetting',
        titleAr: 'IPv4 والتقسيم',
      ),
    ),
  ];
  source.lessonLists['course-01'] = [
    ContentDocument(
      id: 'lesson-01-01',
      data: lessonSummaryData(
        order: 1,
        titleEn: 'First lesson',
        titleAr: 'الدرس الأول',
      ),
    ),
    ContentDocument(
      id: 'lesson-01-02',
      data: lessonSummaryData(
        order: 2,
        titleEn: 'Second lesson',
        titleAr: 'الدرس الثاني',
      ),
    ),
  ];
  return source;
}

models.CourseProgressView _courseProgress({
  String courseId = 'course-01',
  int order = 1,
  String status = 'inProgress',
  int? finalBestScore,
  int finalBestTotal = 10,
}) {
  return models.CourseProgressView(
    courseId: courseId,
    order: order,
    status: status,
    unlockedAt: _updatedAt,
    unlockSource: 'default',
    completedAt: status == 'completed' ? _updatedAt : null,
    finalPassedAt: null,
    finalBestScore: finalBestScore,
    finalBestTotal: finalBestTotal,
    contentVersion: kTestVersion,
    updatedAt: _updatedAt,
  );
}

models.LessonProgressView _lessonProgress({
  String lessonId = 'lesson-01-01',
  int order = 1,
  bool checkpointPassed = false,
  bool isCompleted = false,
  bool lessonQuizPassed = false,
}) {
  return models.LessonProgressView(
    lessonId: lessonId,
    courseId: 'course-01',
    lessonOrder: order,
    checkpointPassed: checkpointPassed,
    checkpointPassedAt: checkpointPassed ? _updatedAt : null,
    checkpointContentVersion: checkpointPassed ? kTestVersion : null,
    isCompleted: isCompleted,
    completedAt: isCompleted ? _updatedAt : null,
    lessonQuizPassed: lessonQuizPassed,
    lessonQuizBestScore: lessonQuizPassed ? 100 : null,
    lastAttemptId: null,
    contentVersion: kTestVersion,
    updatedAt: _updatedAt,
  );
}

models.QuizProgressView _quizProgress({
  String quizId = 'final-quiz-01',
  int attemptsUsed = 0,
  DateTime? cooldownUntil,
  int? bestScorePercent,
  DateTime? passedAt,
}) {
  return models.QuizProgressView(
    quizId: quizId,
    cycleNumber: 1,
    cycleAttemptsUsed: attemptsUsed,
    cooldownUntil: cooldownUntil,
    bestCorrectCount: bestScorePercent == null
        ? null
        : (bestScorePercent / 10).round(),
    bestScorePercent: bestScorePercent,
    totalAttempts: attemptsUsed,
    passedAt: passedAt,
    updatedAt: _updatedAt,
  );
}

models.StudentProgressResponse _progress({
  List<models.CourseProgressView>? courses,
  List<models.LessonProgressView>? lessons,
  List<models.QuizProgressView>? quizzes,
}) {
  return models.StudentProgressResponse(
    courses: courses ?? const [],
    lessons: lessons ?? const [],
    quizzes: quizzes ?? const [],
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en'),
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
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpLearningPath(
  WidgetTester tester, {
  required FakeQuizApi api,
  Locale locale = const Locale('en'),
}) async {
  await _pump(
    tester,
    LearningPathScreen(
      repository: testRepository(_catalogSource()),
      signedIn: true,
      assessmentApi: api,
    ),
    locale: locale,
  );
}

CourseSummary _courseFromSource(FakeContentSource source, String courseId) {
  final doc = source.courseDocs.firstWhere((item) => item.id == courseId);
  return CourseSummary.fromDocument(doc.id, doc.data);
}

Future<void> _pumpCourseDetail(
  WidgetTester tester, {
  required FakeQuizApi api,
  Locale locale = const Locale('en'),
}) async {
  final source = _catalogSource();
  await _pump(
    tester,
    CourseDetailScreen(
      course: _courseFromSource(source, 'course-01'),
      repository: testRepository(source),
      assessmentApi: api,
    ),
    locale: locale,
  );
}

void main() {
  testWidgets('learning path shows server progress and server unlock state', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onProgress: () async => ApiSuccess(
        _progress(
          courses: [
            _courseProgress(status: 'completed'),
            _courseProgress(
              courseId: 'course-02',
              order: 2,
              status: 'unlocked',
            ),
          ],
          lessons: [
            _lessonProgress(isCompleted: true),
            _lessonProgress(
              lessonId: 'lesson-01-02',
              order: 2,
              checkpointPassed: true,
            ),
          ],
          quizzes: [
            _quizProgress(
              attemptsUsed: 2,
              cooldownUntil: DateTime.utc(2026, 1, 1, 12, 30),
              bestScorePercent: 80,
            ),
          ],
        ),
      ),
    );

    await _pumpLearningPath(tester, api: api);

    expect(api.progressRequests, 1);
    expect(find.byKey(const ValueKey('progress-summary-card')), findsOneWidget);
    expect(find.text('Completed lessons: 1'), findsOneWidget);
    expect(find.text('Passed quizzes: 0'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('learning-path-course-course-01')),
        matching: find.text('Completed'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('learning-path-course-course-02')),
        matching: find.text('Open'),
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Next attempt after ${formatProgressTimestamp(DateTime.utc(2026, 1, 1, 12, 30))}',
      ),
      findsOneWidget,
    );

    // The server projection says course-02 is unlocked even though the local
    // catalog cache has no unlock pointer for it; tapping must not show the
    // local locked dialog.
    await tester.tap(
      find.byKey(const ValueKey('learning-path-course-course-02')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CourseDetailScreen), findsOneWidget);
    expect(find.text('Access Restricted'), findsNothing);
  });

  testWidgets('learning path progress failure retries explicitly', (
    tester,
  ) async {
    var attempts = 0;
    final api = FakeQuizApi(
      onProgress: () async {
        attempts += 1;
        if (attempts == 1) {
          return const ApiFailure('UNAVAILABLE', 'offline', 503);
        }
        return ApiSuccess(
          _progress(courses: [_courseProgress(status: 'completed')]),
        );
      },
    );

    await _pumpLearningPath(tester, api: api);

    expect(find.byKey(const ValueKey('progress-error-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('progress-summary-card')), findsNothing);
    expect(api.progressRequests, 1);

    await tester.tap(find.byKey(const ValueKey('progress-retry-button')));
    await tester.pumpAndSettle();

    expect(api.progressRequests, 2);
    expect(find.byKey(const ValueKey('progress-summary-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('progress-error-card')), findsNothing);
  });

  testWidgets('learning path shows empty state for empty server progress', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onProgress: () async => ApiSuccess(_progress()),
    );

    await _pumpLearningPath(tester, api: api);

    expect(find.byKey(const ValueKey('progress-empty-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('progress-summary-card')), findsNothing);
    expect(find.byKey(const ValueKey('progress-error-card')), findsNothing);
  });

  testWidgets('learning path renders Arabic progress in RTL', (tester) async {
    final api = FakeQuizApi(
      onProgress: () async => ApiSuccess(
        _progress(
          courses: [_courseProgress(status: 'inProgress')],
          lessons: [_lessonProgress(isCompleted: true)],
        ),
      ),
    );

    await _pumpLearningPath(tester, api: api, locale: const Locale('ar'));

    expect(
      Directionality.of(
        tester.element(find.byKey(const ValueKey('progress-summary-card'))),
      ),
      TextDirection.rtl,
    );
    expect(find.text('تقدمك'), findsOneWidget);
    expect(find.text('الدروس المكتملة: 1'), findsOneWidget);
    expect(find.text('قيد التقدم'), findsWidgets);
  });

  testWidgets('course detail shows lesson and final quiz server progress', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onProgress: () async => ApiSuccess(
        _progress(
          courses: [
            _courseProgress(status: 'inProgress', finalBestScore: 7),
          ],
          lessons: [
            _lessonProgress(
              checkpointPassed: true,
              isCompleted: true,
              lessonQuizPassed: true,
            ),
            _lessonProgress(lessonId: 'lesson-01-02', order: 2),
          ],
          quizzes: [
            _quizProgress(
              attemptsUsed: 2,
              cooldownUntil: DateTime.utc(2026, 1, 1, 12, 30),
              bestScorePercent: 70,
            ),
          ],
        ),
      ),
    );

    await _pumpCourseDetail(tester, api: api);

    expect(api.progressRequests, 1);
    expect(find.byKey(const ValueKey('course-progress-card')), findsOneWidget);
    expect(find.text('1 of 2 lessons completed'), findsOneWidget);
    expect(find.text('Best final score: 7 of 10'), findsOneWidget);
    expect(find.text('Lesson completed'), findsOneWidget);
    expect(find.text('Checkpoint passed'), findsOneWidget);
    expect(find.text('Lesson quiz passed'), findsOneWidget);
    expect(find.text('Checkpoint not passed'), findsOneWidget);
    expect(find.text('Final quiz not passed'), findsWidgets);
    expect(find.text('Best score: 70%'), findsOneWidget);
    expect(find.text('Attempts used this cycle: 2'), findsOneWidget);
    expect(
      find.textContaining(
        'Next attempt after ${formatProgressTimestamp(DateTime.utc(2026, 1, 1, 12, 30))}',
      ),
      findsOneWidget,
    );
  });

  testWidgets('course detail progress failure retries explicitly', (
    tester,
  ) async {
    var attempts = 0;
    final api = FakeQuizApi(
      onProgress: () async {
        attempts += 1;
        if (attempts == 1) {
          return const ApiFailure('UNAVAILABLE', 'offline', 503);
        }
        return ApiSuccess(
          _progress(
            courses: [_courseProgress(status: 'completed')],
            lessons: [_lessonProgress(isCompleted: true)],
          ),
        );
      },
    );

    await _pumpCourseDetail(tester, api: api);

    expect(find.byKey(const ValueKey('progress-error-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('progress-retry-button')));
    await tester.pumpAndSettle();

    expect(api.progressRequests, 2);
    expect(find.byKey(const ValueKey('course-progress-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('progress-error-card')), findsNothing);
  });

  testWidgets('course detail shows empty state when no progress is recorded', (
    tester,
  ) async {
    final api = FakeQuizApi(
      onProgress: () async => ApiSuccess(_progress()),
    );

    await _pumpCourseDetail(tester, api: api);

    expect(find.byKey(const ValueKey('progress-empty-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('course-progress-card')), findsNothing);
  });

  testWidgets('course detail renders Arabic progress in RTL', (tester) async {
    final api = FakeQuizApi(
      onProgress: () async => ApiSuccess(
        _progress(
          courses: [_courseProgress(status: 'inProgress')],
          lessons: [
            _lessonProgress(
              checkpointPassed: true,
              isCompleted: true,
              lessonQuizPassed: true,
            ),
          ],
        ),
      ),
    );

    await _pumpCourseDetail(
      tester,
      api: api,
      locale: const Locale('ar'),
    );

    expect(
      Directionality.of(
        tester.element(find.byKey(const ValueKey('course-progress-card'))),
      ),
      TextDirection.rtl,
    );
    expect(find.text('تقدمك'), findsOneWidget);
    expect(find.text('اكتمل 1 من 2 درساً'), findsOneWidget);
    expect(find.text('قيد التقدم'), findsOneWidget);
  });

}
