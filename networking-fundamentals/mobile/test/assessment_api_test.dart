import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_api.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart';

http.Response _success(Object? data) {
  return http.Response(
    jsonEncode(<String, dynamic>{'success': true, 'data': data}),
    200,
    headers: {'content-type': 'application/json'},
  );
}

http.Response _failure(
  String code,
  String message,
  int status, {
  Map<String, dynamic>? details,
}) {
  return http.Response(
    jsonEncode(<String, dynamic>{
      'success': false,
      'error': <String, dynamic>{
        'code': code,
        'message': message,
        'details': ?details,
      },
    }),
    status,
    headers: {'content-type': 'application/json'},
  );
}

Map<String, dynamic> _questionJson() {
  return <String, dynamic>{
    'questionIndex': 0,
    'questionId': 'q001',
    'type': 'mcq',
    'prompt': <String, dynamic>{
      'en': 'Which layer routes packets?',
      'ar': 'أي طبقة توجه الحزم؟',
    },
    'options': <Map<String, dynamic>>[
      <String, dynamic>{
        'optionId': 'a',
        'text': <String, dynamic>{'en': 'Network', 'ar': 'الشبكة'},
      },
      <String, dynamic>{
        'optionId': 'b',
        'text': <String, dynamic>{'en': 'Physical', 'ar': 'المادية'},
      },
    ],
  };
}

Map<String, dynamic> _startJson() {
  return <String, dynamic>{
    'attemptId': 'a1',
    'quizId': 'quiz-c01-l01',
    'questionCount': 10,
    'startedAt': '2026-12-25T00:00:00.000Z',
    'deadlineAt': '2026-12-25T00:15:00.000Z',
    'status': 'active',
    'question': _questionJson(),
  };
}

Map<String, dynamic> _reviewItemJson({
  required String questionId,
  String? selectedOptionId,
  required bool isCorrect,
}) {
  return <String, dynamic>{
    'questionId': questionId,
    'selectedOptionId': selectedOptionId,
    'correctOptionId': 'a',
    'isCorrect': isCorrect,
    'explanation': <String, dynamic>{
      'en': 'Explanation for $questionId.',
      'ar': 'شرح $questionId.',
    },
  };
}

AssessmentTokenProvider _fixedToken(String token) {
  return ({required bool forceRefresh}) async => ApiSuccess(token);
}

class _FakeUser implements User {
  _FakeUser({
    this.token = 'token-1',
    this.refreshedToken = 'token-2',
    this.throwOnInitial = false,
    this.throwOnRefresh = false,
  });

  final String? token;
  final String? refreshedToken;
  final bool throwOnInitial;
  final bool throwOnRefresh;
  final List<bool> refreshCalls = <bool>[];

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    refreshCalls.add(forceRefresh);
    if (forceRefresh && throwOnRefresh) {
      throw StateError('refresh failed');
    }
    if (!forceRefresh && throwOnInitial) {
      throw StateError('token fetch failed');
    }
    return forceRefresh ? refreshedToken : token;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth(this.currentUser);

  @override
  final User? currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AssessmentApi operations', () {
    test('submitCheckpointAnswer POSTs fields, preserves the idempotency key, '
        'and parses a bilingual explanation', () async {
      late http.Request captured;
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            captured = request;
            return _success(<String, dynamic>{
              'correct': true,
              'checkpointPassed': true,
              'contentVersion': 'v001',
              'explanation': <String, dynamic>{
                'en': 'Because you picked a.',
                'ar': 'لأنك اخترت أ.',
              },
            });
          }),
        ),
        tokenProvider: _fixedToken('token-1'),
      );

      final result = await api.submitCheckpointAnswer(
        checkpointId: 'cp-01',
        lessonId: 'lesson-01-01',
        selectedOptionId: 'a',
        idempotencyKey: 'idem-1',
      );

      expect(result, isA<ApiSuccess<CheckpointAnswerResponse>>());
      final success = result as ApiSuccess<CheckpointAnswerResponse>;
      expect(success.data.correct, isTrue);
      expect(success.data.checkpointPassed, isTrue);
      expect(success.data.contentVersion, 'v001');
      expect(success.data.explanation!.en, 'Because you picked a.');
      expect(success.data.explanation!.ar, 'لأنك اخترت أ.');
      expect(captured.method, 'POST');
      expect(
        captured.url.path,
        '/demo-networking-p1/us-central1/submitCheckpointAnswer',
      );
      expect(captured.headers['Authorization'], 'Bearer token-1');
      expect(captured.headers['Content-Type'], 'application/json');
      expect(jsonDecode(captured.body), <String, dynamic>{
        'checkpointId': 'cp-01',
        'lessonId': 'lesson-01-01',
        'selectedOptionId': 'a',
        'idempotencyKey': 'idem-1',
      });
    });

    test(
      'submitCheckpointAnswer parses a wrong answer with a null explanation',
      () async {
        final api = AssessmentApi(
          client: ApiClient(
            httpClient: MockClient(
              (request) async => _success(<String, dynamic>{
                'correct': false,
                'checkpointPassed': false,
                'contentVersion': 'v001',
                'explanation': null,
              }),
            ),
          ),
          tokenProvider: _fixedToken('token-1'),
        );

        final result = await api.submitCheckpointAnswer(
          checkpointId: 'cp-01',
          lessonId: 'lesson-01-01',
          selectedOptionId: 'b',
          idempotencyKey: 'idem-1',
        );

        final success = result as ApiSuccess<CheckpointAnswerResponse>;
        expect(success.data.correct, isFalse);
        expect(success.data.checkpointPassed, isFalse);
        expect(success.data.explanation, isNull);
      },
    );

    test('startQuiz POSTs the documented request and parses timestamps and '
        'bilingual question text', () async {
      late http.Request captured;
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            captured = request;
            return _success(_startJson());
          }),
        ),
        tokenProvider: _fixedToken('token-1'),
      );

      final result = await api.startQuiz(
        quizId: 'quiz-c01-l01',
        idempotencyKey: 'idem-2',
      );

      expect(result, isA<ApiSuccess<QuizStartResponse>>());
      final success = result as ApiSuccess<QuizStartResponse>;
      expect(success.data.attemptId, 'a1');
      expect(success.data.quizId, 'quiz-c01-l01');
      expect(success.data.questionCount, 10);
      expect(success.data.status, 'active');
      expect(
        success.data.startedAt.toUtc().toIso8601String(),
        '2026-12-25T00:00:00.000Z',
      );
      expect(
        success.data.deadlineAt.toUtc().toIso8601String(),
        '2026-12-25T00:15:00.000Z',
      );
      expect(success.data.question.type, 'mcq');
      expect(success.data.question.prompt.en, 'Which layer routes packets?');
      expect(success.data.question.prompt.ar, 'أي طبقة توجه الحزم؟');
      expect(success.data.question.options.map((o) => o.optionId), ['a', 'b']);
      expect(success.data.question.options.first.text.ar, 'الشبكة');
      expect(captured.method, 'POST');
      expect(captured.url.path, '/demo-networking-p1/us-central1/startQuiz');
      expect(captured.headers['Authorization'], 'Bearer token-1');
      expect(jsonDecode(captured.body), <String, dynamic>{
        'quizId': 'quiz-c01-l01',
        'idempotencyKey': 'idem-2',
      });
    });

    test('getQuizStatus GETs quizId/questionIndex and parses the acknowledged '
        'answer', () async {
      late http.Request captured;
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            captured = request;
            return _success(<String, dynamic>{
              'attemptId': 'a1',
              'quizId': 'quiz-c01-l01',
              'status': 'active',
              'deadlineAt': '2026-12-25T00:15:00.000Z',
              'question': _questionJson(),
              'acknowledgedAnswer': <String, dynamic>{
                'selectedOptionId': 'a',
                'answerRevision': 1,
                'savedAt': '2026-12-25T00:01:00.000Z',
              },
            });
          }),
        ),
        tokenProvider: _fixedToken('token-1'),
      );

      final result = await api.getQuizStatus(
        quizId: 'quiz-c01-l01',
        questionIndex: '0',
      );

      expect(result, isA<ApiSuccess<QuizStatusResponse>>());
      final success = result as ApiSuccess<QuizStatusResponse>;
      expect(success.data.attemptId, 'a1');
      expect(success.data.quizId, 'quiz-c01-l01');
      expect(success.data.status, 'active');
      expect(success.data.acknowledgedAnswer!.selectedOptionId, 'a');
      expect(success.data.acknowledgedAnswer!.answerRevision, 1);
      expect(
        success.data.acknowledgedAnswer!.savedAt.toUtc().toIso8601String(),
        '2026-12-25T00:01:00.000Z',
      );
      expect(captured.method, 'GET');
      expect(
        captured.url.path,
        '/demo-networking-p1/us-central1/getQuizStatus',
      );
      expect(captured.headers['Authorization'], 'Bearer token-1');
      expect(captured.url.queryParameters, <String, String>{
        'quizId': 'quiz-c01-l01',
        'questionIndex': '0',
      });
    });

    test(
      'getQuizStatus omits questionIndex and parses a null acknowledgedAnswer',
      () async {
        late http.Request captured;
        final api = AssessmentApi(
          client: ApiClient(
            httpClient: MockClient((request) async {
              captured = request;
              return _success(<String, dynamic>{
                'attemptId': 'a1',
                'quizId': 'quiz-c01-l01',
                'status': 'active',
                'deadlineAt': '2026-12-25T00:15:00.000Z',
                'question': _questionJson(),
                'acknowledgedAnswer': null,
              });
            }),
          ),
          tokenProvider: _fixedToken('token-1'),
        );

        final result = await api.getQuizStatus(quizId: 'quiz-c01-l01');

        final success = result as ApiSuccess<QuizStatusResponse>;
        expect(success.data.acknowledgedAnswer, isNull);
        expect(captured.method, 'GET');
        expect(captured.url.queryParameters, <String, String>{
          'quizId': 'quiz-c01-l01',
        });
      },
    );

    test(
      'saveQuizAnswer POSTs expectedRevision and preserves the idempotency key',
      () async {
        late http.Request captured;
        final api = AssessmentApi(
          client: ApiClient(
            httpClient: MockClient((request) async {
              captured = request;
              return _success(<String, dynamic>{
                'attemptId': 'a1',
                'questionId': 'q001',
                'selectedOptionId': 'a',
                'answerRevision': 1,
                'savedAt': '2026-12-25T00:01:00.000Z',
              });
            }),
          ),
          tokenProvider: _fixedToken('token-1'),
        );

        final result = await api.saveQuizAnswer(
          attemptId: 'a1',
          questionId: 'q001',
          selectedOptionId: 'a',
          expectedRevision: 0,
          idempotencyKey: 'idem-3',
        );

        expect(result, isA<ApiSuccess<AnswerSaveResponse>>());
        final success = result as ApiSuccess<AnswerSaveResponse>;
        expect(success.data.attemptId, 'a1');
        expect(success.data.questionId, 'q001');
        expect(success.data.selectedOptionId, 'a');
        expect(success.data.answerRevision, 1);
        expect(
          success.data.savedAt.toUtc().toIso8601String(),
          '2026-12-25T00:01:00.000Z',
        );
        expect(captured.method, 'POST');
        expect(
          captured.url.path,
          '/demo-networking-p1/us-central1/saveQuizAnswer',
        );
        expect(captured.headers['Authorization'], 'Bearer token-1');
        expect(jsonDecode(captured.body), <String, dynamic>{
          'attemptId': 'a1',
          'questionId': 'q001',
          'selectedOptionId': 'a',
          'expectedRevision': 0,
          'idempotencyKey': 'idem-3',
        });
      },
    );

    test(
      'finishQuiz POSTs the documented request and parses the terminal result '
      'and review with bilingual explanations',
      () async {
        late http.Request captured;
        final api = AssessmentApi(
          client: ApiClient(
            httpClient: MockClient((request) async {
              captured = request;
              return _success(<String, dynamic>{
                'attemptId': 'a1',
                'quizId': 'quiz-c01-l01',
                'status': 'finalized',
                'correctCount': 7,
                'questionCount': 10,
                'scorePercent': 70,
                'passed': true,
                'finalizedAt': '2026-12-25T01:00:00.000Z',
                'review': <Map<String, dynamic>>[
                  _reviewItemJson(
                    questionId: 'q001',
                    selectedOptionId: 'a',
                    isCorrect: true,
                  ),
                  _reviewItemJson(
                    questionId: 'q002',
                    selectedOptionId: null,
                    isCorrect: false,
                  ),
                ],
              });
            }),
          ),
          tokenProvider: _fixedToken('token-1'),
        );

        final result = await api.finishQuiz(
          attemptId: 'a1',
          idempotencyKey: 'idem-4',
        );

        expect(result, isA<ApiSuccess<FinishQuizResponse>>());
        final success = result as ApiSuccess<FinishQuizResponse>;
        expect(success.data.status, 'finalized');
        expect(success.data.correctCount, 7);
        expect(success.data.questionCount, 10);
        expect(success.data.scorePercent, 70);
        expect(success.data.passed, isTrue);
        expect(
          success.data.finalizedAt.toUtc().toIso8601String(),
          '2026-12-25T01:00:00.000Z',
        );
        expect(success.data.review.length, 2);
        expect(success.data.review[0].selectedOptionId, 'a');
        expect(success.data.review[0].isCorrect, isTrue);
        expect(success.data.review[0].explanation.en, 'Explanation for q001.');
        expect(success.data.review[0].explanation.ar, 'شرح q001.');
        expect(success.data.review[1].selectedOptionId, isNull);
        expect(success.data.review[1].isCorrect, isFalse);
        expect(captured.method, 'POST');
        expect(captured.url.path, '/demo-networking-p1/us-central1/finishQuiz');
        expect(captured.headers['Authorization'], 'Bearer token-1');
        expect(jsonDecode(captured.body), <String, dynamic>{
          'attemptId': 'a1',
          'idempotencyKey': 'idem-4',
        });
      },
    );

    test('getStudentProgress GETs with no query and parses all progress '
        'projections', () async {
      late http.Request captured;
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            captured = request;
            return _success(<String, dynamic>{
              'courses': <Map<String, dynamic>>[
                <String, dynamic>{
                  'courseId': 'course-01',
                  'order': 1,
                  'status': 'unlocked',
                  'unlockedAt': null,
                  'unlockSource': 'default',
                  'completedAt': null,
                  'finalPassedAt': null,
                  'finalBestScore': null,
                  'finalBestTotal': 20,
                  'contentVersion': 'v001',
                  'updatedAt': '2026-12-25T00:00:00.000Z',
                },
              ],
              'lessons': <Map<String, dynamic>>[
                <String, dynamic>{
                  'lessonId': 'lesson-01-01',
                  'courseId': 'course-01',
                  'lessonOrder': 1,
                  'checkpointPassed': true,
                  'checkpointPassedAt': '2026-12-25T00:00:00.000Z',
                  'checkpointContentVersion': 'v001',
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
                  'quizId': 'quiz-c01-l01',
                  'cycleNumber': 1,
                  'cycleAttemptsUsed': 0,
                  'cooldownUntil': null,
                  'bestCorrectCount': null,
                  'bestScorePercent': null,
                  'totalAttempts': 0,
                  'passedAt': null,
                  'updatedAt': '2026-12-25T00:00:00.000Z',
                },
              ],
            });
          }),
        ),
        tokenProvider: _fixedToken('token-1'),
      );

      final result = await api.getStudentProgress();

      expect(result, isA<ApiSuccess<StudentProgressResponse>>());
      final success = result as ApiSuccess<StudentProgressResponse>;
      expect(success.data.courses.length, 1);
      expect(success.data.courses.first.courseId, 'course-01');
      expect(success.data.courses.first.unlockSource, 'default');
      expect(success.data.courses.first.unlockedAt, isNull);
      expect(success.data.lessons.length, 1);
      expect(success.data.lessons.first.checkpointPassed, isTrue);
      expect(success.data.lessons.first.checkpointContentVersion, 'v001');
      expect(success.data.lessons.first.lessonQuizBestScore, isNull);
      expect(success.data.quizzes.length, 1);
      expect(success.data.quizzes.first.cycleNumber, 1);
      expect(success.data.quizzes.first.cooldownUntil, isNull);
      expect(captured.method, 'GET');
      expect(
        captured.url.path,
        '/demo-networking-p1/us-central1/getStudentProgress',
      );
      expect(captured.headers['Authorization'], 'Bearer token-1');
      expect(captured.url.queryParameters, isEmpty);
      expect(captured.url.hasQuery, isFalse);
    });
  });

  group('AssessmentApi auth and failures', () {
    test(
      'uses the cached token without force-refreshing on the initial request',
      () async {
        final requests = <http.Request>[];
        final user = _FakeUser();
        final api = AssessmentApi(
          client: ApiClient(
            httpClient: MockClient((request) async {
              requests.add(request);
              return _success(<String, dynamic>{
                'courses': <dynamic>[],
                'lessons': <dynamic>[],
                'quizzes': <dynamic>[],
              });
            }),
          ),
          auth: _FakeFirebaseAuth(user),
        );

        final result = await api.getStudentProgress();

        expect(result, isA<ApiSuccess<StudentProgressResponse>>());
        expect(user.refreshCalls, <bool>[false]);
        expect(requests.length, 1);
        expect(requests[0].headers['Authorization'], 'Bearer token-1');
      },
    );

    test('force-refreshes once and retries a POST after HTTP 401 with the same '
        'body and idempotency key', () async {
      final requests = <http.Request>[];
      final user = _FakeUser();
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            requests.add(request);
            if (requests.length == 1) {
              return _failure('UNAUTHENTICATED', 'Token expired.', 401);
            }
            return _success(<String, dynamic>{
              'correct': true,
              'checkpointPassed': true,
              'contentVersion': 'v001',
              'explanation': <String, dynamic>{'en': 'Correct.', 'ar': 'صحيح.'},
            });
          }),
        ),
        auth: _FakeFirebaseAuth(user),
      );

      final result = await api.submitCheckpointAnswer(
        checkpointId: 'cp-01',
        lessonId: 'lesson-01-01',
        selectedOptionId: 'a',
        idempotencyKey: 'idem-1',
      );

      expect(user.refreshCalls, <bool>[false, true]);
      expect(requests.length, 2);
      expect(requests[0].method, 'POST');
      expect(requests[1].method, 'POST');
      expect(requests[0].url.path, requests[1].url.path);
      expect(requests[0].headers['Authorization'], 'Bearer token-1');
      expect(requests[1].headers['Authorization'], 'Bearer token-2');
      expect(requests[1].body, requests[0].body);
      final retriedBody = jsonDecode(requests[1].body) as Map<String, dynamic>;
      expect(retriedBody['idempotencyKey'], 'idem-1');
      expect(retriedBody, <String, dynamic>{
        'checkpointId': 'cp-01',
        'lessonId': 'lesson-01-01',
        'selectedOptionId': 'a',
        'idempotencyKey': 'idem-1',
      });
      final success = result as ApiSuccess<CheckpointAnswerResponse>;
      expect(success.data.correct, isTrue);
    });

    test('force-refreshes once and retries a GET after HTTP 401 with the same '
        'query parameters', () async {
      final requests = <http.Request>[];
      final user = _FakeUser();
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            requests.add(request);
            if (requests.length == 1) {
              return _failure(
                'INVALID_TOKEN',
                'The authentication token is invalid.',
                401,
              );
            }
            return _success(<String, dynamic>{
              'attemptId': 'a1',
              'quizId': 'quiz-c01-l01',
              'status': 'active',
              'deadlineAt': '2026-12-25T00:15:00.000Z',
              'question': _questionJson(),
              'acknowledgedAnswer': null,
            });
          }),
        ),
        auth: _FakeFirebaseAuth(user),
      );

      final result = await api.getQuizStatus(
        quizId: 'quiz-c01-l01',
        questionIndex: '0',
      );

      expect(user.refreshCalls, <bool>[false, true]);
      expect(requests.length, 2);
      expect(requests[0].method, 'GET');
      expect(requests[1].method, 'GET');
      expect(requests[0].url.path, requests[1].url.path);
      expect(requests[0].headers['Authorization'], 'Bearer token-1');
      expect(requests[1].headers['Authorization'], 'Bearer token-2');
      expect(requests[0].url.queryParameters, <String, String>{
        'quizId': 'quiz-c01-l01',
        'questionIndex': '0',
      });
      expect(requests[1].url.queryParameters, requests[0].url.queryParameters);
      expect(requests[1].url.query, requests[0].url.query);
      expect(result, isA<ApiSuccess<QuizStatusResponse>>());
    });

    test('does not retry more than once when a 401 repeats', () async {
      var calls = 0;
      final user = _FakeUser();
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            calls += 1;
            return _failure(
              'INVALID_TOKEN',
              'The authentication token is invalid.',
              401,
            );
          }),
        ),
        auth: _FakeFirebaseAuth(user),
      );

      final result = await api.getStudentProgress();

      expect(calls, 2);
      expect(user.refreshCalls, <bool>[false, true]);
      final failure = result as ApiFailure;
      expect(failure.code, 'INVALID_TOKEN');
      expect(failure.status, 401);
    });

    test('returns non-retryable failures without retrying', () async {
      var calls = 0;
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            calls += 1;
            return _failure(
              'ANSWER_REVISION_CONFLICT',
              'The answer revision is stale.',
              409,
              details: <String, dynamic>{
                'currentRevision': 2,
                'currentAnswer': <String, dynamic>{
                  'selectedOptionId': 'b',
                  'answerRevision': 2,
                  'savedAt': '2026-12-25T00:02:00.000Z',
                },
              },
            );
          }),
        ),
        tokenProvider: _fixedToken('token-1'),
      );

      final result = await api.saveQuizAnswer(
        attemptId: 'a1',
        questionId: 'q001',
        selectedOptionId: 'a',
        expectedRevision: 1,
        idempotencyKey: 'idem-3',
      );

      expect(calls, 1);
      final failure = result as ApiFailure;
      expect(failure.code, 'ANSWER_REVISION_CONFLICT');
      expect(failure.message, 'The answer revision is stale.');
      expect(failure.status, 409);
      expect(failure.isRetryable, isFalse);
    });

    test(
      'returns UNAUTHENTICATED without an HTTP call when no user is signed in',
      () async {
        var calls = 0;
        final api = AssessmentApi(
          client: ApiClient(
            httpClient: MockClient((request) async {
              calls += 1;
              return _success(<String, dynamic>{});
            }),
          ),
          auth: _FakeFirebaseAuth(null),
        );

        final result = await api.startQuiz(
          quizId: 'quiz-c01-l01',
          idempotencyKey: 'idem-2',
        );

        expect(calls, 0);
        final failure = result as ApiFailure;
        expect(failure.code, 'UNAUTHENTICATED');
        expect(failure.message, 'No signed-in user.');
        expect(failure.status, 401);
      },
    );

    test('returns INVALID_TOKEN without an HTTP call when the user exists but '
        'the token is null', () async {
      var calls = 0;
      final user = _FakeUser(token: null, refreshedToken: null);
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            calls += 1;
            return _success(<String, dynamic>{});
          }),
        ),
        auth: _FakeFirebaseAuth(user),
      );

      final result = await api.startQuiz(
        quizId: 'quiz-c01-l01',
        idempotencyKey: 'idem-2',
      );

      expect(calls, 0);
      expect(user.refreshCalls, <bool>[false]);
      final failure = result as ApiFailure;
      expect(failure.code, 'INVALID_TOKEN');
      expect(failure.message, 'The authentication token is unavailable.');
      expect(failure.status, 401);
    });

    test(
      'handles an initial token acquisition exception without crashing',
      () async {
        var calls = 0;
        final user = _FakeUser(throwOnInitial: true);
        final api = AssessmentApi(
          client: ApiClient(
            httpClient: MockClient((request) async {
              calls += 1;
              return _success(<String, dynamic>{});
            }),
          ),
          auth: _FakeFirebaseAuth(user),
        );

        final result = await api.startQuiz(
          quizId: 'quiz-c01-l01',
          idempotencyKey: 'idem-2',
        );

        expect(calls, 0);
        expect(user.refreshCalls, <bool>[false]);
        final failure = result as ApiFailure;
        expect(failure.code, 'INVALID_TOKEN');
        expect(failure.status, 401);
      },
    );

    test(
      'handles a refresh exception without crashing or retrying again',
      () async {
        var calls = 0;
        final user = _FakeUser(throwOnRefresh: true);
        final api = AssessmentApi(
          client: ApiClient(
            httpClient: MockClient((request) async {
              calls += 1;
              return _failure('UNAUTHENTICATED', 'Token expired.', 401);
            }),
          ),
          auth: _FakeFirebaseAuth(user),
        );

        final result = await api.submitCheckpointAnswer(
          checkpointId: 'cp-01',
          lessonId: 'lesson-01-01',
          selectedOptionId: 'a',
          idempotencyKey: 'idem-1',
        );

        expect(calls, 1);
        expect(user.refreshCalls, <bool>[false, true]);
        final failure = result as ApiFailure;
        expect(failure.code, 'UNAUTHENTICATED');
        expect(failure.message, 'Token expired.');
        expect(failure.status, 401);
      },
    );

    test('maps malformed response data to UNEXPECTED_RESPONSE', () async {
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient(
            (request) async => _success(<String, dynamic>{
              'correct': true,
              'checkpointPassed': true,
              'contentVersion': 'v001',
            }),
          ),
        ),
        tokenProvider: _fixedToken('token-1'),
      );

      final result = await api.submitCheckpointAnswer(
        checkpointId: 'cp-01',
        lessonId: 'lesson-01-01',
        selectedOptionId: 'a',
        idempotencyKey: 'idem-1',
      );

      final failure = result as ApiFailure;
      expect(failure.code, 'UNEXPECTED_RESPONSE');
      expect(failure.message, 'Unexpected response from the backend.');
      expect(failure.status, 200);
    });

    test('maps missing progress lists to UNEXPECTED_RESPONSE', () async {
      final api = AssessmentApi(
        client: ApiClient(
          httpClient: MockClient(
            (request) async => _success(<String, dynamic>{
              'courses': <dynamic>[],
              'lessons': <dynamic>[],
            }),
          ),
        ),
        tokenProvider: _fixedToken('token-1'),
      );

      final result = await api.getStudentProgress();

      final failure = result as ApiFailure;
      expect(failure.code, 'UNEXPECTED_RESPONSE');
      expect(failure.status, 200);
    });
  });
}
