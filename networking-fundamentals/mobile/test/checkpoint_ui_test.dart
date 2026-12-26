import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_api.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart'
    as models;
import 'package:networking_fundamentals/features/auth/courses/checkpoint_idempotency.dart';
import 'package:networking_fundamentals/features/auth/courses/lesson_reader_screen.dart';
import 'package:networking_fundamentals/features/content/data/content_source.dart';
import 'package:networking_fundamentals/features/content/domain/content_models.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'support/content_fakes.dart';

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

typedef _SubmitHandler =
    Future<ApiResult<models.CheckpointAnswerResponse>> Function({
      required String checkpointId,
      required String lessonId,
      required String selectedOptionId,
      required String idempotencyKey,
    });

class _FakeAssessmentApi extends AssessmentApi {
  _FakeAssessmentApi(this.onSubmit);

  final _SubmitHandler onSubmit;
  final List<models.CheckpointAnswerRequest> requests = [];

  @override
  Future<ApiResult<models.CheckpointAnswerResponse>> submitCheckpointAnswer({
    required String checkpointId,
    required String lessonId,
    required String selectedOptionId,
    required String idempotencyKey,
  }) {
    requests.add(
      models.CheckpointAnswerRequest(
        checkpointId: checkpointId,
        lessonId: lessonId,
        selectedOptionId: selectedOptionId,
        idempotencyKey: idempotencyKey,
      ),
    );
    return onSubmit(
      checkpointId: checkpointId,
      lessonId: lessonId,
      selectedOptionId: selectedOptionId,
      idempotencyKey: idempotencyKey,
    );
  }
}

_SubmitHandler _returning(models.CheckpointAnswerResponse response) {
  return ({
    required String checkpointId,
    required String lessonId,
    required String selectedOptionId,
    required String idempotencyKey,
  }) async => ApiSuccess(response);
}

_SubmitHandler _failing(ApiFailure failure) {
  return ({
    required String checkpointId,
    required String lessonId,
    required String selectedOptionId,
    required String idempotencyKey,
  }) async => failure;
}

models.CheckpointAnswerResponse _answer({
  required bool correct,
  required bool checkpointPassed,
  String? explanationEn,
  String? explanationAr,
}) {
  return models.CheckpointAnswerResponse(
    correct: correct,
    checkpointPassed: checkpointPassed,
    contentVersion: kTestVersion,
    explanation: explanationEn == null && explanationAr == null
        ? null
        : models.LocalizedText(
            en: explanationEn ?? '',
            ar: explanationAr ?? '',
          ),
  );
}

Map<String, dynamic> _lessonData({
  String checkpointId = 'cp-01',
  String? lessonId,
  String optionAId = 'a',
  String optionBId = 'b',
  Map<String, dynamic>? question,
  Map<String, dynamic>? optionAText,
}) {
  final data = lessonContentData(
    order: 1,
    titleEn: 'Network basics',
    titleAr: 'أساسيات الشبكات',
    sections: [
      {
        'sectionId': 'sec-01',
        'order': 1,
        'type': 'text',
        'text': {'en': 'Lesson body', 'ar': 'نص الدرس'},
      },
    ],
    checkpoint: {
      'checkpointId': checkpointId,
      'afterSectionId': 'sec-01',
      'question':
          question ?? {'en': 'Which option is right?', 'ar': 'أي خيار صحيح؟'},
      'options': [
        {
          'optionId': optionAId,
          'text': optionAText ?? {'en': 'Option A', 'ar': 'الخيار أ'},
        },
        {
          'optionId': optionBId,
          'text': {'en': 'Option B', 'ar': 'الخيار ب'},
        },
      ],
    },
  );
  if (lessonId != null) {
    data['lessonId'] = lessonId;
  }
  return data;
}

Future<void> _pumpReader(
  WidgetTester tester, {
  required _FakeAssessmentApi api,
  Map<String, dynamic>? data,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final source = FakeContentSource();
  source.lessons['course-01/lesson-01-01'] = ContentDocument(
    id: 'lesson-01-01',
    data: data ?? _lessonData(),
  );

  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LessonReaderScreen(
        course: _course,
        lesson: _lesson,
        repository: testRepository(source),
        assessmentApi: api,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectAndSubmit(
  WidgetTester tester, {
  String optionText = 'Option A',
  String submitText = 'Submit answer',
}) async {
  await tester.tap(find.text(optionText));
  await tester.pump();
  await tester.tap(find.text(submitText));
  await tester.pumpAndSettle();
}

void main() {
  final uuidV4Pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  test('generateCheckpointIdempotencyKey produces UUID v4 keys', () {
    final random = Random(1234);
    final keys = List.generate(
      100,
      (_) => generateCheckpointIdempotencyKey(random: random),
    );

    for (final key in keys) {
      expect(key, matches(uuidV4Pattern));
      expect(key[14], '4');
      expect('89ab'.contains(key[19]), isTrue);
    }
    expect(keys.toSet().length, keys.length);

    final secureKey = generateCheckpointIdempotencyKey();
    expect(secureKey, matches(uuidV4Pattern));
  });

  testWidgets(
    'obsolete assessment CTA is absent while checkpoint submission still works',
    (tester) async {
      final api = _FakeAssessmentApi(
        _returning(
          _answer(
            correct: true,
            checkpointPassed: true,
            explanationEn: 'Saved through the checkpoint card.',
            explanationAr: 'تم الحفظ عبر بطاقة نقطة التحقق.',
          ),
        ),
      );

      await _pumpReader(tester, api: api);

      expect(find.text('Check availability'), findsNothing);
      expect(find.text('Submit answer'), findsOneWidget);

      await _selectAndSubmit(tester);

      expect(api.requests, hasLength(1));
      expect(find.text('Saved — correct'), findsOneWidget);
    },
  );

  testWidgets('selecting an option does not send a request', (tester) async {
    final api = _FakeAssessmentApi(
      _returning(_answer(correct: true, checkpointPassed: true)),
    );

    await _pumpReader(tester, api: api);
    await tester.tap(find.text('Option A'));
    await tester.pump();

    expect(api.requests, isEmpty);
    expect(find.text('Selected locally — not submitted yet.'), findsOneWidget);
    expect(find.text('Saved — correct'), findsNothing);
    expect(find.text('Saved — incorrect'), findsNothing);
  });

  testWidgets(
    'submits exact identifiers and displays backend-confirmed result',
    (tester) async {
      final api = _FakeAssessmentApi(
        _returning(
          _answer(
            correct: true,
            checkpointPassed: true,
            explanationEn: 'Because A is right.',
            explanationAr: 'لأن أ صحيح.',
          ),
        ),
      );

      await _pumpReader(tester, api: api);
      await _selectAndSubmit(tester);

      expect(api.requests, hasLength(1));
      final request = api.requests.single;
      expect(request.checkpointId, 'cp-01');
      expect(request.lessonId, 'lesson-01-01');
      expect(request.selectedOptionId, 'a');
      expect(request.idempotencyKey, matches(uuidV4Pattern));

      expect(find.text('Saved — correct'), findsOneWidget);
      expect(find.text('Checkpoint passed'), findsOneWidget);
      expect(find.text('Explanation'), findsOneWidget);
      expect(find.text('Because A is right.'), findsOneWidget);
      expect(find.text('Selected locally — not submitted yet.'), findsNothing);
    },
  );

  testWidgets('pending state prevents duplicate requests and option changes', (
    tester,
  ) async {
    final completer = Completer<ApiResult<models.CheckpointAnswerResponse>>();
    final api = _FakeAssessmentApi(
      ({
        required String checkpointId,
        required String lessonId,
        required String selectedOptionId,
        required String idempotencyKey,
      }) => completer.future,
    );

    await _pumpReader(tester, api: api);
    await tester.tap(find.text('Option A'));
    await tester.pump();

    await tester.tap(find.text('Submit answer'));
    await tester.tap(find.text('Submit answer'));
    await tester.pump();

    expect(api.requests, hasLength(1));
    expect(find.text('Submitting answer...'), findsOneWidget);

    await tester.tap(find.text('Option B'));
    await tester.pump();
    expect(api.requests, hasLength(1));

    completer.complete(
      ApiSuccess(_answer(correct: true, checkpointPassed: true)),
    );
    await tester.pumpAndSettle();

    expect(api.requests, hasLength(1));
    expect(api.requests.single.selectedOptionId, 'a');
    expect(find.text('Saved — correct'), findsOneWidget);
  });

  testWidgets(
    'incorrect answer is saved-but-incorrect and changing selection clears result with a new UUID',
    (tester) async {
      var calls = 0;
      final api = _FakeAssessmentApi(({
        required String checkpointId,
        required String lessonId,
        required String selectedOptionId,
        required String idempotencyKey,
      }) async {
        calls += 1;
        if (calls == 1) {
          return ApiSuccess(_answer(correct: false, checkpointPassed: false));
        }
        return ApiSuccess(
          _answer(
            correct: true,
            checkpointPassed: true,
            explanationEn: 'Now correct.',
            explanationAr: 'الآن صحيح.',
          ),
        );
      });

      await _pumpReader(tester, api: api);
      await _selectAndSubmit(tester);

      expect(find.text('Saved — incorrect'), findsOneWidget);
      expect(find.text('Checkpoint not passed'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Explanation'), findsNothing);
      final firstKey = api.requests.single.idempotencyKey;
      expect(firstKey, matches(uuidV4Pattern));

      await tester.tap(find.text('Option B'));
      await tester.pump();

      expect(find.text('Saved — incorrect'), findsNothing);
      expect(
        find.text('Selected locally — not submitted yet.'),
        findsOneWidget,
      );
      expect(find.text('Submit answer'), findsOneWidget);

      await tester.tap(find.text('Submit answer'));
      await tester.pumpAndSettle();

      expect(api.requests, hasLength(2));
      expect(api.requests[1].selectedOptionId, 'b');
      expect(api.requests[1].idempotencyKey, isNot(firstKey));
      expect(api.requests[1].idempotencyKey, matches(uuidV4Pattern));
      expect(find.text('Saved — correct'), findsOneWidget);
    },
  );

  testWidgets('try again clears the saved incorrect result for a new attempt', (
    tester,
  ) async {
    final api = _FakeAssessmentApi(
      _returning(_answer(correct: false, checkpointPassed: false)),
    );

    await _pumpReader(tester, api: api);
    await _selectAndSubmit(tester);

    expect(find.text('Saved — incorrect'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Saved — incorrect'), findsNothing);
    expect(find.text('Checkpoint not passed'), findsNothing);
    expect(find.text('Selected locally — not submitted yet.'), findsOneWidget);
    expect(find.text('Submit answer'), findsOneWidget);
  });

  testWidgets(
    'incorrect answer with checkpointPassed true shows the prior pass',
    (tester) async {
      final api = _FakeAssessmentApi(
        _returning(_answer(correct: false, checkpointPassed: true)),
      );

      await _pumpReader(tester, api: api);
      await _selectAndSubmit(tester);

      expect(find.text('Saved — incorrect'), findsOneWidget);
      expect(find.text('This checkpoint was already passed.'), findsOneWidget);
      expect(find.text('Saved — correct'), findsNothing);
      expect(find.text('Checkpoint not passed'), findsNothing);
      expect(find.text('Try again'), findsNothing);
      expect(find.text('Explanation'), findsNothing);
    },
  );

  testWidgets(
    'failure preserves selection and UUID, and retry sends the identical request',
    (tester) async {
      var calls = 0;
      final api = _FakeAssessmentApi(({
        required String checkpointId,
        required String lessonId,
        required String selectedOptionId,
        required String idempotencyKey,
      }) async {
        calls += 1;
        if (calls == 1) {
          return const ApiFailure(
            'SERVICE_UNAVAILABLE',
            'Temporary failure.',
            503,
          );
        }
        return ApiSuccess(
          _answer(
            correct: true,
            checkpointPassed: true,
            explanationEn: 'Recovered.',
            explanationAr: 'تم التعافي.',
          ),
        );
      });

      await _pumpReader(tester, api: api);
      await _selectAndSubmit(tester, optionText: 'Option B');

      expect(api.requests, hasLength(1));
      expect(
        find.text(
          'The assessment service is temporarily unavailable. Your answer was not saved. Try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Saved — correct'), findsNothing);
      expect(find.text('Saved — incorrect'), findsNothing);
      expect(
        tester.widget<Text>(find.text('Option B')).style?.color,
        Colors.white,
      );
      final firstRequest = api.requests.single.toJson();
      expect(firstRequest['idempotencyKey'], matches(uuidV4Pattern));

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(api.requests, hasLength(2));
      expect(api.requests[1].toJson(), firstRequest);
      expect(find.text('Saved — correct'), findsOneWidget);
    },
  );

  final errorMessages = <String, (int, String)>{
    'NETWORK_ERROR': (
      0,
      'Cannot reach the server. Your answer was not saved. Check your connection and try again.',
    ),
    'NETWORK_TIMEOUT': (
      0,
      'The server did not respond in time. Your answer was not saved. Try again.',
    ),
    'UNAUTHENTICATED': (
      401,
      'Sign in to submit your answer. Your answer was not saved.',
    ),
    'INVALID_TOKEN': (
      401,
      'Your session has expired. Sign in again to submit your answer. Your answer was not saved.',
    ),
    'SERVICE_UNAVAILABLE': (
      503,
      'The assessment service is temporarily unavailable. Your answer was not saved. Try again.',
    ),
    'INVALID_REQUEST': (
      400,
      'This answer could not be submitted. Check your selection and try again. Your answer was not saved.',
    ),
    'NOT_FOUND': (
      404,
      'This checkpoint is no longer available in the active lesson content. Reload the lesson and try again.',
    ),
    'IDEMPOTENCY_KEY_CONFLICT': (
      409,
      'This submission conflicted with an earlier request. Select your answer again or reload the lesson.',
    ),
    'UNEXPECTED_RESPONSE': (
      200,
      'The server returned an unexpected response. Your answer was not saved. Try again.',
    ),
  };

  for (final entry in errorMessages.entries) {
    testWidgets('handles ${entry.key} without saving or auto-retrying', (
      tester,
    ) async {
      final api = _FakeAssessmentApi(
        _failing(ApiFailure(entry.key, 'Backend failure.', entry.value.$1)),
      );

      await _pumpReader(tester, api: api);
      await _selectAndSubmit(tester);

      expect(api.requests, hasLength(1));
      expect(find.text(entry.value.$2), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Saved — correct'), findsNothing);
      expect(find.text('Saved — incorrect'), findsNothing);
      expect(find.text('Checkpoint passed'), findsNothing);
    });
  }

  testWidgets('blocks submission when checkpointId is empty', (tester) async {
    final api = _FakeAssessmentApi(
      _returning(_answer(correct: true, checkpointPassed: true)),
    );

    await _pumpReader(
      tester,
      api: api,
      data: _lessonData(checkpointId: ''),
    );
    expect(
      find.text(
        'This checkpoint is missing required identifiers and cannot be submitted.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Option A'));
    await tester.pump();
    final submit = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Submit answer'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(submit.onPressed, isNull);

    await tester.tap(find.text('Submit answer'), warnIfMissed: false);
    await tester.pump();
    expect(api.requests, isEmpty);
  });

  testWidgets('blocks submission when lessonId is empty', (tester) async {
    final api = _FakeAssessmentApi(
      _returning(_answer(correct: true, checkpointPassed: true)),
    );

    await _pumpReader(
      tester,
      api: api,
      data: _lessonData(lessonId: ''),
    );
    expect(
      find.text(
        'This checkpoint is missing required identifiers and cannot be submitted.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Option A'));
    await tester.pump();
    final submit = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Submit answer'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(submit.onPressed, isNull);

    await tester.tap(find.text('Submit answer'), warnIfMissed: false);
    await tester.pump();
    expect(api.requests, isEmpty);
  });

  testWidgets('blocks submission when option identifiers are empty', (
    tester,
  ) async {
    final api = _FakeAssessmentApi(
      _returning(_answer(correct: true, checkpointPassed: true)),
    );

    await _pumpReader(
      tester,
      api: api,
      data: _lessonData(optionAId: '', optionBId: ''),
    );

    await tester.tap(find.text('Option A'), warnIfMissed: false);
    await tester.pump();
    final submit = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Submit answer'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(submit.onPressed, isNull);

    await tester.tap(find.text('Submit answer'), warnIfMissed: false);
    await tester.pump();
    expect(api.requests, isEmpty);
  });

  testWidgets('Arabic locale renders Arabic text and RTL direction', (
    tester,
  ) async {
    final api = _FakeAssessmentApi(
      _returning(
        _answer(
          correct: true,
          checkpointPassed: true,
          explanationEn: 'English explanation.',
          explanationAr: 'شرح عربي.',
        ),
      ),
    );

    await _pumpReader(
      tester,
      api: api,
      locale: const Locale('ar'),
      data: _lessonData(
        question: {'en': 'English question', 'ar': 'سؤال عربي'},
        optionAText: {'en': 'Option A', 'ar': 'الخيار أ'},
      ),
    );

    expect(find.text('سؤال عربي'), findsOneWidget);
    expect(find.text('الخيار أ'), findsOneWidget);
    expect(find.text('إرسال الإجابة'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('سؤال عربي'))),
      TextDirection.rtl,
    );

    await _selectAndSubmit(
      tester,
      optionText: 'الخيار أ',
      submitText: 'إرسال الإجابة',
    );

    expect(find.text('تم الحفظ — صحيح'), findsOneWidget);
    expect(find.text('تم اجتياز نقطة التحقق'), findsOneWidget);
    expect(find.text('الشرح'), findsOneWidget);
    expect(find.text('شرح عربي.'), findsOneWidget);
    expect(find.text('English explanation.'), findsNothing);
  });

  testWidgets('Arabic locale falls back to English when Arabic is empty', (
    tester,
  ) async {
    final api = _FakeAssessmentApi(
      _returning(
        _answer(
          correct: true,
          checkpointPassed: true,
          explanationEn: 'English fallback explanation.',
          explanationAr: '',
        ),
      ),
    );

    await _pumpReader(
      tester,
      api: api,
      locale: const Locale('ar'),
      data: _lessonData(
        question: {'en': 'English fallback question', 'ar': ''},
        optionAText: {'en': 'English fallback option', 'ar': ''},
      ),
    );

    expect(find.text('English fallback question'), findsOneWidget);
    expect(find.text('English fallback option'), findsOneWidget);

    await _selectAndSubmit(
      tester,
      optionText: 'English fallback option',
      submitText: 'إرسال الإجابة',
    );

    expect(find.text('English fallback explanation.'), findsOneWidget);
    expect(find.text('تم الحفظ — صحيح'), findsOneWidget);
  });
}
