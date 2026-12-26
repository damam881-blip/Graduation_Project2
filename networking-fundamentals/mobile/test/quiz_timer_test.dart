import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpDate;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_api.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart'
    as models;
import 'package:networking_fundamentals/features/auth/courses/quiz_timer.dart';

Map<String, dynamic> _startData() {
  return <String, dynamic>{
    'attemptId': 'attempt-1',
    'quizId': 'quiz-1',
    'questionCount': 1,
    'startedAt': '2026-01-01T10:00:00.000Z',
    'deadlineAt': '2026-01-01T10:15:00.000Z',
    'status': 'active',
    'question': <String, dynamic>{
      'questionIndex': 0,
      'questionId': 'q-0',
      'type': 'mcq',
      'prompt': <String, dynamic>{'en': 'Q', 'ar': 'Q'},
      'options': <dynamic>[
        <String, dynamic>{
          'optionId': 'a',
          'text': <String, dynamic>{'en': 'A', 'ar': 'A'},
        },
        <String, dynamic>{
          'optionId': 'b',
          'text': <String, dynamic>{'en': 'B', 'ar': 'B'},
        },
      ],
    },
  };
}

void main() {
  group('ServerDateCapturingClient', () {
    test('parses a case-insensitive Date response header', () async {
      final client = ServerDateCapturingClient(
        MockClient((request) async {
          return http.Response(
            '{}',
            200,
            headers: <String, String>{'dAtE': 'Wed, 21 Oct 2015 07:28:00 GMT'},
          );
        }),
      );

      final dated = await runWithServerDate(
        () => client.get(Uri.parse('https://example.test/start')),
      );

      expect(dated.value.statusCode, 200);
      expect(dated.serverDate, DateTime.utc(2015, 10, 21, 7, 28));
    });

    test('leaves serverDate null when Date is missing or invalid', () async {
      final missing = ServerDateCapturingClient(
        MockClient((request) async => http.Response('{}', 200)),
      );
      final invalid = ServerDateCapturingClient(
        MockClient(
          (request) async => http.Response(
            '{}',
            200,
            headers: const <String, String>{'Date': 'not a date'},
          ),
        ),
      );

      final missingDated = await runWithServerDate(
        () => missing.get(Uri.parse('https://example.test/missing')),
      );
      final invalidDated = await runWithServerDate(
        () => invalid.get(Uri.parse('https://example.test/invalid')),
      );

      expect(missingDated.value.statusCode, 200);
      expect(missingDated.serverDate, isNull);
      expect(invalidDated.value.statusCode, 200);
      expect(invalidDated.serverDate, isNull);
    });

    test('keeps concurrent responses isolated in their own zones', () async {
      final slowGate = Completer<void>();
      final fastGate = Completer<void>();
      final client = ServerDateCapturingClient(
        MockClient((request) async {
          if (request.url.path == '/slow') {
            await slowGate.future;
            return http.Response(
              '{}',
              200,
              headers: const <String, String>{
                'Date': 'Wed, 21 Oct 2015 07:28:00 GMT',
              },
            );
          }
          await fastGate.future;
          return http.Response(
            '{}',
            200,
            headers: const <String, String>{
              'Date': 'Thu, 22 Oct 2015 08:00:00 GMT',
            },
          );
        }),
      );

      final slowFuture = runWithServerDate(
        () => client.get(Uri.parse('https://example.test/slow')),
      );
      final fastFuture = runWithServerDate(
        () => client.get(Uri.parse('https://example.test/fast')),
      );

      fastGate.complete();
      final fast = await fastFuture;
      slowGate.complete();
      final slow = await slowFuture;

      expect(fast.serverDate, DateTime.utc(2015, 10, 22, 8));
      expect(slow.serverDate, DateTime.utc(2015, 10, 21, 7, 28));
    });

    test(
      'associates an AssessmentApi response Date with its request zone',
      () async {
        final client = ServerDateCapturingClient(
          MockClient((request) async {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'attemptId': 'attempt-1',
                  'quizId': 'quiz-1',
                  'questionCount': 1,
                  'startedAt': '2015-10-21T07:15:00.000Z',
                  'deadlineAt': '2015-10-21T07:30:00.000Z',
                  'status': 'active',
                  'question': <String, dynamic>{
                    'questionIndex': 0,
                    'questionId': 'q-0',
                    'type': 'mcq',
                    'prompt': <String, dynamic>{'en': 'Q', 'ar': 'س'},
                    'options': <dynamic>[
                      <String, dynamic>{
                        'optionId': 'a',
                        'text': <String, dynamic>{'en': 'A', 'ar': 'أ'},
                      },
                      <String, dynamic>{
                        'optionId': 'b',
                        'text': <String, dynamic>{'en': 'B', 'ar': 'ب'},
                      },
                    ],
                  },
                },
              }),
              200,
              headers: const <String, String>{
                'DATE': 'Wed, 21 Oct 2015 07:28:00 GMT',
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }),
        );
        final api = AssessmentApi(
          client: ApiClient(httpClient: client),
          tokenProvider: ({required bool forceRefresh}) async =>
              const ApiSuccess<String>('test-token'),
        );

        final dated = await runWithServerDate(
          () => api.startQuiz(
            quizId: 'quiz-1',
            idempotencyKey: '00000000-0000-4000-8000-000000000001',
          ),
        );

        expect(dated.value, isA<ApiSuccess<models.QuizStartResponse>>());
        expect(dated.serverDate, DateTime.utc(2015, 10, 21, 7, 28));
        final response =
            (dated.value as ApiSuccess<models.QuizStartResponse>).data;
        final timer = QuizTimer.fromServerResponse(
          deadlineAt: response.deadlineAt,
          serverDate: dated.serverDate,
          monotonicClock: () => Duration.zero,
          wallClock: () => DateTime.utc(2026, 1, 1, 10),
        );
        // Server Date 07:28 plus the 07:30 deadline leaves 2 minutes.
        expect(timer.remaining, const Duration(minutes: 2));
        expect(timer.isExpired, isFalse);
      },
    );

    test(
      'does not reuse a Date from a 401 when the authenticated retry has none',
      () async {
        var calls = 0;
        final client = ServerDateCapturingClient(
          MockClient((request) async {
            calls += 1;
            if (calls == 1) {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': false,
                  'error': <String, dynamic>{
                    'code': 'UNAUTHENTICATED',
                    'message': 'Token expired.',
                  },
                }),
                401,
                headers: <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                  'Date': HttpDate.format(DateTime.utc(2015, 10, 21, 7, 28)),
                },
              );
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': _startData(),
              }),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }),
        );
        final refreshCalls = <bool>[];
        final api = AssessmentApi(
          client: ApiClient(httpClient: client),
          tokenProvider: ({required bool forceRefresh}) async {
            refreshCalls.add(forceRefresh);
            return ApiSuccess(forceRefresh ? 'refreshed-token' : 'token');
          },
        );

        final dated = await runWithServerDate(
          () => api.startQuiz(
            quizId: 'quiz-1',
            idempotencyKey: '00000000-0000-4000-8000-000000000001',
          ),
        );

        expect(dated.value, isA<ApiSuccess<models.QuizStartResponse>>());
        expect(refreshCalls, <bool>[false, true]);
        expect(dated.serverDate, isNull);
      },
    );

    test(
      'uses the Date from the authenticated retry and ignores an invalid one',
      () async {
        Future<Dated<ApiResult<models.QuizStartResponse>>> runRetry({
          required String? retryDate,
        }) {
          var calls = 0;
          final client = ServerDateCapturingClient(
            MockClient((request) async {
              calls += 1;
              if (calls == 1) {
                return http.Response(
                  jsonEncode(<String, dynamic>{
                    'success': false,
                    'error': <String, dynamic>{
                      'code': 'UNAUTHENTICATED',
                      'message': 'Token expired.',
                    },
                  }),
                  401,
                  headers: const <String, String>{
                    'content-type': 'application/json; charset=utf-8',
                  },
                );
              }
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': _startData(),
                }),
                200,
                headers: <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                  'Date': ?retryDate,
                },
              );
            }),
          );
          final api = AssessmentApi(
            client: ApiClient(httpClient: client),
            tokenProvider: ({required bool forceRefresh}) async =>
                ApiSuccess(forceRefresh ? 'refreshed-token' : 'token'),
          );
          return runWithServerDate(
            () => api.startQuiz(
              quizId: 'quiz-1',
              idempotencyKey: '00000000-0000-4000-8000-000000000001',
            ),
          );
        }

        final dated = await runRetry(
          retryDate: HttpDate.format(DateTime.utc(2026, 1, 1, 10, 2)),
        );
        expect(dated.value, isA<ApiSuccess<models.QuizStartResponse>>());
        expect(dated.serverDate, DateTime.utc(2026, 1, 1, 10, 2));

        final invalid = await runRetry(retryDate: 'not a date');
        expect(invalid.value, isA<ApiSuccess<models.QuizStartResponse>>());
        expect(invalid.serverDate, isNull);
      },
    );
  });

  group('QuizTimer', () {
    test('anchors remaining time from server deadline and server Date', () {
      var elapsed = Duration.zero;
      final timer = QuizTimer.fromServerResponse(
        deadlineAt: DateTime.utc(2026, 1, 1, 12),
        serverDate: DateTime.utc(2026, 1, 1, 11, 59),
        monotonicClock: () => elapsed,
        wallClock: () => DateTime.utc(1999, 1, 1),
      );

      expect(timer.remaining, const Duration(minutes: 1));
      expect(QuizTimer.format(timer.remaining), '01:00');

      elapsed = const Duration(seconds: 17);
      expect(timer.remaining, const Duration(seconds: 43));
      expect(timer.isExpired, isFalse);

      elapsed = const Duration(seconds: 60);
      expect(timer.remaining, Duration.zero);
      expect(timer.isExpired, isTrue);
      expect(QuizTimer.format(timer.remaining), '00:00');

      elapsed = const Duration(seconds: 90);
      expect(timer.remaining, Duration.zero);
      expect(timer.deadlineAt, DateTime.utc(2026, 1, 1, 12));
    });

    test('uses local wall clock only as the initial fallback anchor', () {
      var elapsed = Duration.zero;
      var wallNow = DateTime.utc(2026, 1, 1, 11, 59, 30);

      final timer = QuizTimer.fromServerResponse(
        deadlineAt: DateTime.utc(2026, 1, 1, 12),
        serverDate: null,
        monotonicClock: () => elapsed,
        wallClock: () => wallNow,
      );
      expect(timer.remaining, const Duration(seconds: 30));

      // Changing the device wall clock later must not move the countdown.
      wallNow = DateTime.utc(2030, 1, 1);
      expect(timer.remaining, const Duration(seconds: 30));

      elapsed = const Duration(seconds: 10);
      expect(timer.remaining, const Duration(seconds: 20));

      // An explicit server Date takes precedence over the local fallback.
      final serverAnchored = QuizTimer.fromServerResponse(
        deadlineAt: DateTime.utc(2026, 1, 1, 12),
        serverDate: DateTime.utc(2026, 1, 1, 11, 58),
        monotonicClock: () => elapsed,
        wallClock: () => wallNow,
      );
      expect(serverAnchored.remaining, const Duration(minutes: 2));
    });

    test(
      're-anchors from later server responses without moving the deadline',
      () {
        var elapsed = Duration.zero;
        final timer = QuizTimer.fromServerResponse(
          deadlineAt: DateTime.utc(2026, 1, 1, 12),
          serverDate: DateTime.utc(2026, 1, 1, 11, 50),
          monotonicClock: () => elapsed,
        );
        expect(timer.remaining, const Duration(minutes: 10));

        elapsed = const Duration(seconds: 15);
        expect(timer.remaining, const Duration(minutes: 9, seconds: 45));

        timer.reanchor(DateTime.utc(2026, 1, 1, 11, 59));
        expect(timer.remaining, const Duration(minutes: 1));
        expect(timer.deadlineAt, DateTime.utc(2026, 1, 1, 12));

        elapsed += const Duration(seconds: 20);
        expect(timer.remaining, const Duration(seconds: 40));
      },
    );

    test('formats partial seconds without showing zero early', () {
      expect(QuizTimer.format(const Duration(milliseconds: 1)), '00:01');
      expect(QuizTimer.format(const Duration(seconds: 59)), '00:59');
      expect(QuizTimer.format(const Duration(seconds: 60)), '01:00');
      expect(QuizTimer.format(const Duration(seconds: 61)), '01:01');
      expect(QuizTimer.format(const Duration(seconds: -1)), '00:00');
    });
  });
}
