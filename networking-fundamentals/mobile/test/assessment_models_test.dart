import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart';

Map<String, dynamic> _questionJson() {
  return <String, dynamic>{
    'questionIndex': 3,
    'questionId': 'q004',
    'type': 'mcq',
    'prompt': <String, dynamic>{'en': 'Pick one.', 'ar': 'اختر واحدًا.'},
    'options': <Map<String, dynamic>>[
      <String, dynamic>{
        'optionId': 'a',
        'text': <String, dynamic>{'en': 'A', 'ar': 'أ'},
      },
      <String, dynamic>{
        'optionId': 'b',
        'text': <String, dynamic>{'en': 'B', 'ar': 'ب'},
      },
    ],
  };
}

Map<String, dynamic> _finishJson({required String status}) {
  return <String, dynamic>{
    'attemptId': 'a1',
    'quizId': 'quiz-c01-l01',
    'status': status,
    'correctCount': 7,
    'questionCount': 10,
    'scorePercent': 70,
    'passed': true,
    'finalizedAt': '2026-12-25T01:00:00.000Z',
    'review': <Map<String, dynamic>>[
      <String, dynamic>{
        'questionId': 'q001',
        'selectedOptionId': 'a',
        'correctOptionId': 'a',
        'isCorrect': true,
        'explanation': <String, dynamic>{'en': 'Correct.', 'ar': 'صحيح.'},
      },
      <String, dynamic>{
        'questionId': 'q002',
        'selectedOptionId': null,
        'correctOptionId': 'b',
        'isCorrect': false,
        'explanation': <String, dynamic>{'en': 'Incorrect.', 'ar': 'غير صحيح.'},
      },
    ],
  };
}

Map<String, dynamic> _progressJson() {
  return <String, dynamic>{
    'courses': <Map<String, dynamic>>[
      <String, dynamic>{
        'courseId': 'course-01',
        'order': 1,
        'status': 'completed',
        'unlockedAt': '2026-12-25T00:00:00.000Z',
        'unlockSource': 'finalPass',
        'completedAt': '2026-12-25T02:00:00.000Z',
        'finalPassedAt': '2026-12-25T01:30:00.000Z',
        'finalBestScore': 15,
        'finalBestTotal': 20,
        'contentVersion': 'v001',
        'updatedAt': '2026-12-25T02:00:00.000Z',
      },
    ],
    'lessons': <Map<String, dynamic>>[
      <String, dynamic>{
        'lessonId': 'lesson-02-01',
        'courseId': 'course-02',
        'lessonOrder': 1,
        'checkpointPassed': false,
        'checkpointPassedAt': null,
        'checkpointContentVersion': null,
        'isCompleted': false,
        'completedAt': null,
        'lessonQuizPassed': false,
        'lessonQuizBestScore': null,
        'lastAttemptId': null,
        'contentVersion': 'v001',
        'updatedAt': '2026-12-25T00:00:00.000Z',
      },
    ],
    'quizzes': <Map<String, dynamic>>[
      <String, dynamic>{
        'quizId': 'quiz-c01-final',
        'cycleNumber': 2,
        'cycleAttemptsUsed': 0,
        'cooldownUntil': '2026-12-25T03:00:00.000Z',
        'bestCorrectCount': 15,
        'bestScorePercent': 75,
        'totalAttempts': 4,
        'passedAt': '2026-12-25T01:30:00.000Z',
        'updatedAt': '2026-12-25T02:30:00.000Z',
      },
    ],
  };
}

void main() {
  group('LocalizedText', () {
    test('serializes and parses bilingual {en, ar} text', () {
      const text = LocalizedText(en: 'Hello', ar: 'مرحبا');

      expect(text.toJson(), <String, dynamic>{'en': 'Hello', 'ar': 'مرحبا'});
      final parsed = LocalizedText.fromJson(<String, dynamic>{
        'en': 'Hello',
        'ar': 'مرحبا',
      });
      expect(parsed.en, 'Hello');
      expect(parsed.ar, 'مرحبا');
    });

    test('rejects missing or non-string language fields', () {
      expect(
        () => LocalizedText.fromJson(<String, dynamic>{'en': 'Hello'}),
        throwsFormatException,
      );
      expect(
        () => LocalizedText.fromJson(<String, dynamic>{'en': 1, 'ar': 'x'}),
        throwsFormatException,
      );
    });
  });

  group('Request serialization', () {
    test('CheckpointAnswerRequest keeps all documented fields', () {
      const request = CheckpointAnswerRequest(
        checkpointId: 'cp-01',
        lessonId: 'lesson-01-01',
        selectedOptionId: 'a',
        idempotencyKey: 'idem-checkpoint',
      );

      expect(request.toJson(), <String, dynamic>{
        'checkpointId': 'cp-01',
        'lessonId': 'lesson-01-01',
        'selectedOptionId': 'a',
        'idempotencyKey': 'idem-checkpoint',
      });
    });

    test('QuizStartRequest keeps quizId and idempotencyKey', () {
      const request = QuizStartRequest(
        quizId: 'quiz-c01-l01',
        idempotencyKey: 'idem-start',
      );

      expect(request.toJson(), <String, dynamic>{
        'quizId': 'quiz-c01-l01',
        'idempotencyKey': 'idem-start',
      });
    });

    test('AnswerSaveRequest keeps expectedRevision and idempotencyKey', () {
      const request = AnswerSaveRequest(
        attemptId: 'a1',
        questionId: 'q001',
        selectedOptionId: 'b',
        expectedRevision: 2,
        idempotencyKey: 'idem-save',
      );

      expect(request.toJson(), <String, dynamic>{
        'attemptId': 'a1',
        'questionId': 'q001',
        'selectedOptionId': 'b',
        'expectedRevision': 2,
        'idempotencyKey': 'idem-save',
      });
    });

    test('FinishQuizRequest keeps attemptId and idempotencyKey', () {
      const request = FinishQuizRequest(
        attemptId: 'a1',
        idempotencyKey: 'idem-finish',
      );

      expect(request.toJson(), <String, dynamic>{
        'attemptId': 'a1',
        'idempotencyKey': 'idem-finish',
      });
    });
  });

  group('QuizStartResponse', () {
    test('parses timestamps as UTC DateTime and bilingual options', () {
      final response = QuizStartResponse.fromJson(<String, dynamic>{
        'attemptId': 'a1',
        'quizId': 'quiz-c01-l01',
        'questionCount': 10,
        'startedAt': '2026-12-25T00:00:00.000Z',
        'deadlineAt': '2026-12-25T00:15:00.000Z',
        'status': 'active',
        'question': _questionJson(),
      });

      expect(response.startedAt.isUtc, isTrue);
      expect(response.deadlineAt.isUtc, isTrue);
      expect(response.deadlineAt.toIso8601String(), '2026-12-25T00:15:00.000Z');
      expect(response.question.questionIndex, 3);
      expect(response.question.type, 'mcq');
      expect(response.question.prompt.ar, 'اختر واحدًا.');
      expect(response.question.options[1].text.en, 'B');
    });

    test('rejects missing fields and malformed shapes', () {
      final base = <String, dynamic>{
        'attemptId': 'a1',
        'quizId': 'quiz-c01-l01',
        'questionCount': 10,
        'startedAt': '2026-12-25T00:00:00.000Z',
        'deadlineAt': '2026-12-25T00:15:00.000Z',
        'status': 'active',
        'question': _questionJson(),
      };

      expect(
        () => QuizStartResponse.fromJson(
          Map<String, dynamic>.of(base)..remove('deadlineAt'),
        ),
        throwsFormatException,
      );
      expect(
        () => QuizStartResponse.fromJson(
          Map<String, dynamic>.of(base)..['startedAt'] = 'not-a-timestamp',
        ),
        throwsFormatException,
      );
      expect(
        () => QuizStartResponse.fromJson(
          Map<String, dynamic>.of(base)
            ..['question'] = <String, dynamic>{
              ..._questionJson(),
              'options': 'not-a-list',
            },
        ),
        throwsFormatException,
      );
    });
  });

  group('CheckpointAnswerResponse', () {
    test('parses an incorrect answer with a null explanation', () {
      final response = CheckpointAnswerResponse.fromJson(<String, dynamic>{
        'correct': false,
        'checkpointPassed': false,
        'contentVersion': 'v001',
        'explanation': null,
      });

      expect(response.correct, isFalse);
      expect(response.checkpointPassed, isFalse);
      expect(response.explanation, isNull);
    });

    test('rejects a response missing the nullable explanation field', () {
      expect(
        () => CheckpointAnswerResponse.fromJson(<String, dynamic>{
          'correct': true,
          'checkpointPassed': true,
          'contentVersion': 'v001',
        }),
        throwsFormatException,
      );
    });
  });

  group('QuizStatusResponse', () {
    test('parses a null acknowledged answer', () {
      final response = QuizStatusResponse.fromJson(<String, dynamic>{
        'attemptId': 'a1',
        'quizId': 'quiz-c01-l01',
        'status': 'active',
        'deadlineAt': '2026-12-25T00:15:00.000Z',
        'question': _questionJson(),
        'acknowledgedAnswer': null,
      });

      expect(response.acknowledgedAnswer, isNull);
    });

    test('parses an acknowledged answer and rejects a missing key', () {
      final json = <String, dynamic>{
        'attemptId': 'a1',
        'quizId': 'quiz-c01-l01',
        'status': 'active',
        'deadlineAt': '2026-12-25T00:15:00.000Z',
        'question': _questionJson(),
        'acknowledgedAnswer': <String, dynamic>{
          'selectedOptionId': 'b',
          'answerRevision': 2,
          'savedAt': '2026-12-25T00:02:00.000Z',
        },
      };

      final response = QuizStatusResponse.fromJson(json);
      expect(response.acknowledgedAnswer!.selectedOptionId, 'b');
      expect(response.acknowledgedAnswer!.answerRevision, 2);
      expect(
        response.acknowledgedAnswer!.savedAt.toUtc().toIso8601String(),
        '2026-12-25T00:02:00.000Z',
      );

      expect(
        () => QuizStatusResponse.fromJson(
          Map<String, dynamic>.of(json)..remove('acknowledgedAnswer'),
        ),
        throwsFormatException,
      );
    });
  });

  group('FinishQuizResponse', () {
    test('parses finalized and expired terminal statuses with review', () {
      final finalized = FinishQuizResponse.fromJson(
        _finishJson(status: 'finalized'),
      );
      expect(finalized.status, 'finalized');
      expect(finalized.passed, isTrue);
      expect(finalized.review.first.explanation.en, 'Correct.');
      expect(finalized.review.first.explanation.ar, 'صحيح.');
      expect(finalized.review[1].selectedOptionId, isNull);
      expect(finalized.review[1].isCorrect, isFalse);

      final expired = FinishQuizResponse.fromJson(
        _finishJson(status: 'expired'),
      );
      expect(expired.status, 'expired');
      expect(expired.review.length, 2);
    });

    test('rejects missing fields and malformed review data', () {
      final json = _finishJson(status: 'finalized');

      expect(
        () => FinishQuizResponse.fromJson(
          Map<String, dynamic>.of(json)..remove('finalizedAt'),
        ),
        throwsFormatException,
      );
      expect(
        () => FinishQuizResponse.fromJson(
          Map<String, dynamic>.of(json)..['review'] = 'not-a-list',
        ),
        throwsFormatException,
      );
      expect(
        () => FinishQuizResponse.fromJson(
          Map<String, dynamic>.of(json)
            ..['review'] = <Map<String, dynamic>>[
              <String, dynamic>{
                'questionId': 'q001',
                'selectedOptionId': 'a',
                'correctOptionId': 'a',
                'isCorrect': true,
                'explanation': <String, dynamic>{'en': 'Correct.'},
              },
            ],
        ),
        throwsFormatException,
      );
    });
  });

  group('StudentProgressResponse', () {
    test('parses every projection and nullable progress field', () {
      final response = StudentProgressResponse.fromJson(_progressJson());

      final course = response.courses.single;
      expect(course.courseId, 'course-01');
      expect(course.order, 1);
      expect(course.status, 'completed');
      expect(course.unlockedAt, isNotNull);
      expect(course.unlockSource, 'finalPass');
      expect(course.completedAt, isNotNull);
      expect(course.finalPassedAt, isNotNull);
      expect(course.finalBestScore, 15);
      expect(course.finalBestTotal, 20);
      expect(course.contentVersion, 'v001');
      expect(course.updatedAt.isUtc, isTrue);

      final lesson = response.lessons.single;
      expect(lesson.lessonId, 'lesson-02-01');
      expect(lesson.lessonOrder, 1);
      expect(lesson.checkpointPassed, isFalse);
      expect(lesson.checkpointPassedAt, isNull);
      expect(lesson.checkpointContentVersion, isNull);
      expect(lesson.isCompleted, isFalse);
      expect(lesson.completedAt, isNull);
      expect(lesson.lessonQuizPassed, isFalse);
      expect(lesson.lessonQuizBestScore, isNull);
      expect(lesson.lastAttemptId, isNull);

      final quiz = response.quizzes.single;
      expect(quiz.quizId, 'quiz-c01-final');
      expect(quiz.cycleNumber, 2);
      expect(quiz.cycleAttemptsUsed, 0);
      expect(quiz.cooldownUntil, isNotNull);
      expect(quiz.bestCorrectCount, 15);
      expect(quiz.bestScorePercent, 75);
      expect(quiz.totalAttempts, 4);
      expect(quiz.passedAt, isNotNull);
    });

    test('rejects missing collections or projection keys', () {
      final json = _progressJson();
      final courseWithoutUnlockSource = Map<String, dynamic>.of(
        (json['courses'] as List).first as Map<String, dynamic>,
      )..remove('unlockSource');

      expect(
        () => StudentProgressResponse.fromJson(
          Map<String, dynamic>.of(json)..remove('quizzes'),
        ),
        throwsFormatException,
      );
      expect(
        () => StudentProgressResponse.fromJson(
          Map<String, dynamic>.of(json)
            ..['courses'] = <Map<String, dynamic>>[courseWithoutUnlockSource],
        ),
        throwsFormatException,
      );
    });
  });
}
