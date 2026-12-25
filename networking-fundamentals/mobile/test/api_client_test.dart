import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';

void main() {
  group('ApiClient', () {
    test(
      'posts JSON with a bearer token and parses the success envelope',
      () async {
        late http.Request captured;
        final client = ApiClient(
          httpClient: MockClient((request) async {
            captured = request;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{'uid': 'abc', 'role': 'student'},
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final result = await client.postJson(
          'profile',
          idToken: 'token-123',
          body: <String, dynamic>{'displayName': 'Sara'},
        );

        expect(result, isA<ApiSuccess<Map<String, dynamic>>>());
        final success = result as ApiSuccess<Map<String, dynamic>>;
        expect(success.data['uid'], 'abc');
        expect(captured.method, 'POST');
        expect(captured.url.path, contains('/profile'));
        expect(captured.headers['Authorization'], 'Bearer token-123');
        expect(captured.headers['Content-Type'], 'application/json');
        expect(jsonDecode(captured.body), <String, dynamic>{
          'displayName': 'Sara',
        });
      },
    );

    test('parses the documented error envelope', () async {
      final client = ApiClient(
        httpClient: MockClient((request) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'FORBIDDEN',
                'message': 'You do not have permission.',
              },
            }),
            403,
          );
        }),
      );

      final result = await client.postJson('profile', idToken: 'token');

      expect(result, isA<ApiFailure>());
      final failure = result as ApiFailure;
      expect(failure.code, 'FORBIDDEN');
      expect(failure.message, 'You do not have permission.');
      expect(failure.status, 403);
      expect(failure.isRetryable, isFalse);
    });

    test('maps malformed responses to UNEXPECTED_RESPONSE', () async {
      final client = ApiClient(
        httpClient: MockClient(
          (request) async => http.Response('not json', 500),
        ),
      );

      final result = await client.postJson('profile', idToken: 'token');

      final failure = result as ApiFailure;
      expect(failure.code, 'UNEXPECTED_RESPONSE');
      expect(failure.message, 'Unexpected response from the backend.');
      expect(failure.status, 500);
    });

    test('maps transport failures to a retryable NETWORK_ERROR', () async {
      final client = ApiClient(
        httpClient: MockClient(
          (request) async => throw Exception('socket closed'),
        ),
      );

      final result = await client.postJson('profile', idToken: 'token');

      final failure = result as ApiFailure;
      expect(failure.code, 'NETWORK_ERROR');
      expect(failure.status, 0);
      expect(failure.isRetryable, isTrue);
    });

    test('marks a backend 503 as retryable', () async {
      final client = ApiClient(
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'PROFILE_UNAVAILABLE',
                'message': 'The profile service is temporarily unavailable.',
              },
            }),
            503,
          ),
        ),
      );

      final result = await client.postJson('profile', idToken: 'token');

      final failure = result as ApiFailure;
      expect(failure.code, 'PROFILE_UNAVAILABLE');
      expect(failure.status, 503);
      expect(failure.isRetryable, isTrue);
    });

    test(
      'gets JSON with a bearer token and encoded query parameters',
      () async {
        late http.Request captured;
        final client = ApiClient(
          httpClient: MockClient((request) async {
            captured = request;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{'attemptId': 'a1'},
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        const query = <String, String>{
          'quizId': 'quiz-c01/l01&x=y',
          'questionIndex': '0',
        };
        final result = await client.getJson(
          'getQuizStatus',
          idToken: 'token-123',
          query: query,
        );

        expect(result, isA<ApiSuccess<Map<String, dynamic>>>());
        final success = result as ApiSuccess<Map<String, dynamic>>;
        expect(success.data['attemptId'], 'a1');
        expect(captured.method, 'GET');
        expect(
          captured.url.path,
          '/demo-networking-p1/us-central1/getQuizStatus',
        );
        expect(captured.url.queryParameters, query);
        expect(captured.url.query, Uri(queryParameters: query).query);
        expect(captured.url.query, isNot(contains('quiz-c01/l01&x=y')));
        expect(captured.headers['Authorization'], 'Bearer token-123');
        expect(captured.headers.containsKey('Content-Type'), isFalse);
      },
    );

    test('parses the documented error envelope for GET', () async {
      final client = ApiClient(
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'NOT_FOUND',
                'message': 'Unknown quiz.',
              },
            }),
            404,
          ),
        ),
      );

      final result = await client.getJson(
        'getQuizStatus',
        idToken: 'token',
        query: <String, String>{'quizId': 'quiz-unknown'},
      );

      final failure = result as ApiFailure;
      expect(failure.code, 'NOT_FOUND');
      expect(failure.message, 'Unknown quiz.');
      expect(failure.status, 404);
      expect(failure.isRetryable, isFalse);
    });

    test('maps malformed GET responses to UNEXPECTED_RESPONSE', () async {
      final client = ApiClient(
        httpClient: MockClient(
          (request) async => http.Response('not json', 200),
        ),
      );

      final result = await client.getJson(
        'getStudentProgress',
        idToken: 'token',
      );

      final failure = result as ApiFailure;
      expect(failure.code, 'UNEXPECTED_RESPONSE');
      expect(failure.message, 'Unexpected response from the backend.');
      expect(failure.status, 200);
    });
  });

  test('ApiFailure constants are stable', () async {
    const failure = ApiFailure('NETWORK_TIMEOUT', 'Timed out.', 0);

    expect(failure.isRetryable, isTrue);
    expect(failure.code, 'NETWORK_TIMEOUT');
    expect(failure.status, 0);
  });

  test('ApiConfig builds the documented emulator URL', () {
    expect(ApiConfig.projectId, 'demo-networking-p1');
    expect(
      ApiConfig.baseUrl,
      'http://127.0.0.1:5001/demo-networking-p1/us-central1',
    );
  });
}
