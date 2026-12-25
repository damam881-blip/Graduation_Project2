import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:networking_fundamentals/core/api/ai_api.dart';
import 'package:networking_fundamentals/core/api/ai_models.dart';
import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_api.dart';
import 'package:networking_fundamentals/features/auth/courses/ai_chat_session.dart';
import 'package:networking_fundamentals/features/auth/courses/ai_tutor_screen.dart';
import 'package:networking_fundamentals/features/auth/session_cleanup.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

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

Map<String, dynamic> _replyJson({
  String answer = 'Based on the approved course content:\n\nA LAN covers a small area.',
  String language = 'en',
  String mode = 'general',
  bool grounded = true,
}) {
  return <String, dynamic>{
    'answer': answer,
    'language': language,
    'mode': mode,
    'contentVersion': 'v003',
    'grounded': grounded,
    'citations': grounded
        ? <Map<String, dynamic>>[
            <String, dynamic>{
              'sourceId': 'lesson-01-01#sec-03',
              'courseId': 'course-01',
              'lessonId': 'lesson-01-01',
              'sectionId': 'sec-03',
              'lessonTitle': 'What is a Network?',
              'courseTitle': 'Networking Foundations',
            },
          ]
        : <dynamic>[],
    'model': 'grounded-retrieval-v1',
  };
}

AssessmentTokenProvider _fixedToken(String token) {
  return ({required bool forceRefresh}) async => ApiSuccess(token);
}

AiApi _api(
  MockClientHandler handler, {
  AssessmentTokenProvider? tokenProvider,
}) {
  return AiApi(
    client: ApiClient(httpClient: MockClient(handler)),
    tokenProvider: tokenProvider ?? _fixedToken('token-1'),
  );
}

class _RecordingTokenProvider {
  final List<bool> calls = <bool>[];

  Future<ApiResult<String>> call({required bool forceRefresh}) async {
    calls.add(forceRefresh);
    return ApiSuccess(forceRefresh ? 'token-2' : 'token-1');
  }
}

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth(this.currentUser);

  @override
  final User? currentUser;

  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AiApi', () {
    test('sends the documented request and parses a grounded reply', () async {
      http.Request? captured;
      final api = _api((request) async {
        captured = request;
        return _success(
          _replyJson(
            language: 'ar',
            mode: 'course',
            answer: 'إجابة مستندة إلى الدرس.',
          ),
        );
      });

      final result = await api.sendMessage(
        question: 'ما هو VLSM؟',
        language: 'ar',
        mode: AiChatMode.course,
        courseId: 'course-03',
        lessonId: 'lesson-03-02',
        contentVersion: 'v003',
        history: const [
          AiHistoryMessage(role: AiChatRole.user, content: 'مرحبا'),
        ],
      );

      expect(result, isA<ApiSuccess<AiChatReply>>());
      final reply = (result as ApiSuccess<AiChatReply>).data;
      expect(reply.answer, 'إجابة مستندة إلى الدرس.');
      expect(reply.language, 'ar');
      expect(reply.mode, AiChatMode.course);
      expect(reply.contentVersion, 'v003');
      expect(reply.grounded, isTrue);
      expect(reply.model, 'grounded-retrieval-v1');
      expect(reply.citations.single.sourceId, 'lesson-01-01#sec-03');
      expect(reply.citations.single.lessonTitle, 'What is a Network?');

      expect(captured, isNotNull);
      expect(captured!.url.path, endsWith('/invokeAi'));
      expect(captured!.headers['Authorization'], 'Bearer token-1');
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['question'], 'ما هو VLSM؟');
      expect(body['language'], 'ar');
      expect(body['mode'], 'course');
      expect(body['courseId'], 'course-03');
      expect(body['lessonId'], 'lesson-03-02');
      expect(body['contentVersion'], 'v003');
      expect(body['history'], <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'مرحبا'},
      ]);
    });

    test('omits course scoping and content version when not supplied', () async {
      http.Request? captured;
      final api = _api((request) async {
        captured = request;
        return _success(_replyJson());
      });

      await api.sendMessage(
        question: 'What is a LAN?',
        language: 'en',
        mode: AiChatMode.general,
      );

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['mode'], 'general');
      expect(body.containsKey('courseId'), isFalse);
      expect(body.containsKey('lessonId'), isFalse);
      expect(body.containsKey('contentVersion'), isFalse);
      expect(body['history'], isEmpty);
    });

    test('refreshes the token once on 401 and retries', () async {
      final tokens = _RecordingTokenProvider();
      final requests = <http.Request>[];
      final api = _api((request) async {
        requests.add(request);
        if (requests.length == 1) {
          return _failure('UNAUTHENTICATED', 'Token expired.', 401);
        }
        return _success(_replyJson());
      }, tokenProvider: tokens.call);

      final result = await api.sendMessage(
        question: 'What is a LAN?',
        language: 'en',
        mode: AiChatMode.general,
      );

      expect(result, isA<ApiSuccess<AiChatReply>>());
      expect(tokens.calls, <bool>[false, true]);
      expect(requests, hasLength(2));
      expect(requests.first.headers['Authorization'], 'Bearer token-1');
      expect(requests.last.headers['Authorization'], 'Bearer token-2');
    });

    test('does not retry more than once and surfaces the second 401', () async {
      final tokens = _RecordingTokenProvider();
      var calls = 0;
      final api = _api((request) async {
        calls += 1;
        return _failure('UNAUTHENTICATED', 'Token expired.', 401);
      }, tokenProvider: tokens.call);

      final result = await api.sendMessage(
        question: 'What is a LAN?',
        language: 'en',
        mode: AiChatMode.general,
      );

      expect(result, isA<ApiFailure>());
      expect((result as ApiFailure).code, 'UNAUTHENTICATED');
      expect(calls, 2);
      expect(tokens.calls, <bool>[false, true]);
    });

    test('fails closed when no token can be acquired', () async {
      var calls = 0;
      final unauthenticated = AiApi(
        client: ApiClient(
          httpClient: MockClient((request) async {
            calls += 1;
            return _success(_replyJson());
          }),
        ),
        auth: _FakeFirebaseAuth(null),
      );

      final result = await unauthenticated.sendMessage(
        question: 'What is a LAN?',
        language: 'en',
        mode: AiChatMode.general,
      );

      expect(result, isA<ApiFailure>());
      expect((result as ApiFailure).code, 'UNAUTHENTICATED');
      expect(calls, 0);
    });

    test('maps malformed replies to UNEXPECTED_RESPONSE', () async {
      for (final data in <Object?>[
        <String, dynamic>{},
        <String, dynamic>{..._replyJson(), 'language': 'fr'},
        <String, dynamic>{
          ..._replyJson(),
          'citations': <Map<String, dynamic>>[
            <String, dynamic>{'sourceId': 'only-this'},
          ],
        },
        <String, dynamic>{..._replyJson(), 'grounded': 'yes'},
      ]) {
        final api = _api((request) async => _success(data));
        final result = await api.sendMessage(
          question: 'What is a LAN?',
          language: 'en',
          mode: AiChatMode.general,
        );
        expect(result, isA<ApiFailure>(), reason: '$data');
        final failure = result as ApiFailure;
        expect(failure.code, 'UNEXPECTED_RESPONSE');
        expect(failure.isRetryable, isFalse);
      }
    });

    test('passes through backend error codes including quiz block', () async {
      final api = _api(
        (request) async =>
            _failure('STATE_CONFLICT', 'Active quiz blocks AI tutor.', 409),
      );

      final result = await api.sendMessage(
        question: 'What is a LAN?',
        language: 'en',
        mode: AiChatMode.general,
      );

      expect(result, isA<ApiFailure>());
      final failure = result as ApiFailure;
      expect(failure.code, 'STATE_CONFLICT');
      expect(failure.status, 409);
    });
  });

  group('AiChatSession', () {
    test('keeps history in memory and trims it for requests', () {
      final session = AiChatSession();
      for (var i = 0; i < 12; i++) {
        session.addMessage(
          AiChatMessage(role: AiChatRole.user, text: 'message $i'),
        );
      }

      final history = session.historyForRequest();
      expect(history, hasLength(10));
      expect(history.first.content, 'message 2');
      expect(history.last.content, 'message 11');
      expect(history.first.roleWire, 'user');
    });

    test('clear removes messages and invalidates in-flight replies', () {
      final session = AiChatSession();
      session.addMessage(
        const AiChatMessage(role: AiChatRole.user, text: 'hello'),
      );
      final revision = session.revision;
      expect(session.isCurrent(revision), isTrue);

      session.clear();

      expect(session.messages, isEmpty);
      expect(session.isCurrent(revision), isFalse);
    });

    test('quiz holds block sending and release once the quiz exits', () {
      final session = AiChatSession();
      final revision = session.revision;

      session.enterQuiz();
      expect(session.quizActive, isTrue);
      expect(session.isCurrent(revision), isFalse);

      session.enterQuiz();
      session.exitQuiz();
      expect(session.quizActive, isTrue);
      session.exitQuiz();
      expect(session.quizActive, isFalse);
      // Replies started before the quiz stay discarded.
      expect(session.isCurrent(revision), isFalse);
    });
  });

  group('AiTutorScreen', () {
    Future<void> pump(
      WidgetTester tester,
      Widget child, {
      Locale locale = const Locale('en'),
    }) async {
      tester.view.physicalSize = const Size(800, 1800);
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

    testWidgets('sends a general question and renders answer with citations', (
      tester,
    ) async {
      final session = AiChatSession();
      Map<String, dynamic>? sentBody;
      final api = _api((request) async {
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _success(_replyJson());
      });

      await pump(
        tester,
        AiTutorScreen(aiApi: api, session: session),
      );

      await tester.enterText(
        find.byKey(const ValueKey('ai-tutor-input')),
        'What is a LAN?',
      );
      await tester.tap(find.byKey(const ValueKey('ai-tutor-send')));
      await tester.pumpAndSettle();

      expect(sentBody?['question'], 'What is a LAN?');
      expect(sentBody?['mode'], 'general');
      expect(sentBody?['language'], 'en');
      expect(session.messages, hasLength(2));
      expect(find.text('What is a LAN?'), findsOneWidget);
      expect(
        find.textContaining('A LAN covers a small area.'),
        findsOneWidget,
      );
      expect(find.text('Sources'), findsOneWidget);
      expect(
        find.textContaining('Networking Foundations — What is a Network?'),
        findsOneWidget,
      );
      expect(
        find.textContaining('lesson-01-01#sec-03'),
        findsOneWidget,
      );
    });

    testWidgets('passes lesson context in Arabic course mode', (tester) async {
      final session = AiChatSession();
      Map<String, dynamic>? sentBody;
      final api = _api((request) async {
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _success(
          _replyJson(
            language: 'ar',
            mode: 'course',
            answer: 'إجابة من الدرس المعتمد.',
          ),
        );
      });

      await pump(
        tester,
        AiTutorScreen(
          initialIsCourseContext: true,
          courseId: 'course-01',
          lessonId: 'lesson-01-01',
          lessonTitle: 'الدرس الأول',
          aiApi: api,
          session: session,
        ),
        locale: const Locale('ar'),
      );

      await tester.enterText(
        find.byKey(const ValueKey('ai-tutor-input')),
        'ما هي الشبكة المحلية؟',
      );
      await tester.tap(find.byKey(const ValueKey('ai-tutor-send')));
      await tester.pumpAndSettle();

      expect(sentBody?['mode'], 'course');
      expect(sentBody?['language'], 'ar');
      expect(sentBody?['courseId'], 'course-01');
      expect(sentBody?['lessonId'], 'lesson-01-01');
      expect(find.text('إجابة من الدرس المعتمد.'), findsOneWidget);
      expect(find.text('المصادر'), findsOneWidget);
      final direction = Directionality.of(
        tester.element(find.byType(AiTutorScreen)),
      );
      expect(direction, TextDirection.rtl);
    });

    testWidgets('renders an honest ungrounded state without citations', (
      tester,
    ) async {
      final session = AiChatSession();
      final api = _api(
        (request) async => _success(
          _replyJson(
            grounded: false,
            answer: "I couldn't find this in the approved course content.",
          ),
        ),
      );

      await pump(tester, AiTutorScreen(aiApi: api, session: session));

      await tester.tap(find.byKey(const ValueKey('ai-suggestion-1')));
      await tester.pumpAndSettle();

      expect(
        find.text("I couldn't find this in the approved course content."),
        findsOneWidget,
      );
      expect(find.text('Not found in approved course content'), findsOneWidget);
      expect(find.text('Sources'), findsNothing);
    });

    testWidgets('shows service errors and retries without duplicating the user message', (
      tester,
    ) async {
      final session = AiChatSession();
      var calls = 0;
      final api = _api((request) async {
        calls += 1;
        if (calls == 1) {
          return _failure('SERVICE_UNAVAILABLE', 'Tutor is down.', 503);
        }
        return _success(_replyJson());
      });
      // The retry is only offered when a request is retryable; SERVICE_UNAVAILABLE
      // is still shown with an explicit Retry action.
      await pump(tester, AiTutorScreen(aiApi: api, session: session));

      await tester.enterText(
        find.byKey(const ValueKey('ai-tutor-input')),
        'What is a LAN?',
      );
      await tester.tap(find.byKey(const ValueKey('ai-tutor-send')));
      await tester.pumpAndSettle();

      expect(
        find.text('The tutor is temporarily unavailable. Try again later.'),
        findsOneWidget,
      );
      expect(session.messages, hasLength(1));

      await tester.tap(find.byKey(const ValueKey('ai-tutor-retry')));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(session.messages, hasLength(2));
      expect(find.text('What is a LAN?'), findsOneWidget);
      expect(
        find.textContaining('A LAN covers a small area.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('ai-tutor-error')), findsNothing);
    });

    testWidgets('shows a dedicated busy message for rate limiting', (
      tester,
    ) async {
      final session = AiChatSession();
      final api = _api(
        (request) async => _failure(
          'SERVICE_UNAVAILABLE',
          'Too many requests.',
          503,
          details: <String, dynamic>{'reason': 'RATE_LIMITED'},
        ),
      );

      await pump(tester, AiTutorScreen(aiApi: api, session: session));

      await tester.enterText(
        find.byKey(const ValueKey('ai-tutor-input')),
        'What is a LAN?',
      );
      await tester.tap(find.byKey(const ValueKey('ai-tutor-send')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "You're sending messages too quickly. Wait a moment and try again.",
        ),
        findsOneWidget,
      );
      expect(
        find.text('The tutor is temporarily unavailable. Try again later.'),
        findsNothing,
      );
      expect(session.messages, hasLength(1));
    });

    testWidgets('blocks the chat while a quiz is active and restores history after', (
      tester,
    ) async {
      final session = AiChatSession();
      final api = _api((request) async => _success(_replyJson()));
      await pump(tester, AiTutorScreen(aiApi: api, session: session));

      await tester.tap(find.byKey(const ValueKey('ai-suggestion-1')));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);

      session.enterQuiz();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('ai-tutor-quiz-blocked')), findsOneWidget);
      expect(find.text('Tutor paused during quizzes'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(
        find.textContaining('A LAN covers a small area.'),
        findsNothing,
      );

      session.exitQuiz();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('ai-tutor-quiz-blocked')), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(
        find.textContaining('A LAN covers a small area.'),
        findsOneWidget,
      );
    });

    testWidgets('discards an in-flight reply when a quiz starts', (
      tester,
    ) async {
      final session = AiChatSession();
      final completer = Completer<http.Response>();
      var calls = 0;
      final api = _api((request) {
        calls += 1;
        return completer.future;
      });
      await pump(tester, AiTutorScreen(aiApi: api, session: session));

      await tester.enterText(
        find.byKey(const ValueKey('ai-tutor-input')),
        'What is a LAN?',
      );
      await tester.tap(find.byKey(const ValueKey('ai-tutor-send')));
      await tester.pump();
      expect(calls, 1);
      expect(find.byKey(const ValueKey('ai-tutor-thinking')), findsOneWidget);

      session.enterQuiz();
      await tester.pump();
      completer.complete(_success(_replyJson()));
      await tester.pumpAndSettle();

      expect(session.messages, hasLength(1));
      expect(find.byKey(const ValueKey('ai-tutor-quiz-blocked')), findsOneWidget);

      session.exitQuiz();
      await tester.pumpAndSettle();
      expect(session.messages, hasLength(1));
      expect(
        find.textContaining('A LAN covers a small area.'),
        findsNothing,
      );
    });

    testWidgets('clear removes the visible conversation', (tester) async {
      final session = AiChatSession();
      final api = _api((request) async => _success(_replyJson()));
      await pump(tester, AiTutorScreen(aiApi: api, session: session));

      await tester.tap(find.byKey(const ValueKey('ai-suggestion-1')));
      await tester.pumpAndSettle();
      expect(session.messages, hasLength(2));

      await tester.tap(find.byKey(const ValueKey('ai-tutor-clear')));
      await tester.pumpAndSettle();

      expect(session.messages, isEmpty);
      expect(find.byKey(const ValueKey('ai-tutor-empty')), findsOneWidget);
    });
  });

  test('sign-out clears the in-memory AI chat session', () async {
    final session = AiChatSession();
    session.addMessage(
      const AiChatMessage(role: AiChatRole.user, text: 'private question'),
    );
    session.enterQuiz();

    final cleared = await SessionCleanup.signOutAndClear(
      auth: _FakeFirebaseAuth(null),
      clearFirestorePersistence: () async {},
      signOut: () async {},
      aiChatSession: session,
    );

    expect(cleared, isTrue);
    expect(session.messages, isEmpty);
    expect(session.quizActive, isFalse);
  });
}
