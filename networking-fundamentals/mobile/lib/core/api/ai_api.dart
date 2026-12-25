import 'package:firebase_auth/firebase_auth.dart';

import 'ai_models.dart';
import 'api_client.dart';
import 'assessment_api.dart';

/// Client for the trusted backend AI proxy (`invokeAi`).
///
/// Uses the same single force-refresh retry on HTTP 401 as the N4 assessment
/// client. It never talks to the FastAPI service directly.
class AiApi {
  AiApi({
    ApiClient? client,
    FirebaseAuth? auth,
    AssessmentTokenProvider? tokenProvider,
  }) : _client = client ?? ApiClient(),
       _tokenProvider =
           tokenProvider ??
           (({required bool forceRefresh}) =>
               AssessmentApi.defaultTokenProvider(
                 forceRefresh: forceRefresh,
                 auth: auth,
               ));

  final ApiClient _client;
  final AssessmentTokenProvider _tokenProvider;

  Future<ApiResult<String>> _acquireToken({required bool forceRefresh}) async {
    try {
      return await _tokenProvider(forceRefresh: forceRefresh);
    } catch (_) {
      return const ApiFailure(
        'INVALID_TOKEN',
        'The authentication token is unavailable.',
        401,
      );
    }
  }

  Future<ApiResult<Map<String, dynamic>>> _authedPost(String path, Map<String, dynamic> body) async {
    Future<ApiResult<Map<String, dynamic>>> request(String idToken) =>
        _client.postJson(path, idToken: idToken, body: body);
    final initialToken = await _acquireToken(forceRefresh: false);
    if (initialToken is ApiFailure) return initialToken;
    if (initialToken is! ApiSuccess<String>) throw StateError('Unreachable API result.');
    var result = await request(initialToken.data);
    if (result is ApiFailure && result.status == 401) {
      final refreshed = await _acquireToken(forceRefresh: true);
      if (refreshed is ApiSuccess<String>) {
        result = await request(refreshed.data);
      }
    }
    return result;
  }

  Future<ApiResult<Map<String, dynamic>>> _authedGet(String path) async {
    Future<ApiResult<Map<String, dynamic>>> request(String idToken) =>
        _client.getJson(path, idToken: idToken);
    final initialToken = await _acquireToken(forceRefresh: false);
    if (initialToken is ApiFailure) return initialToken;
    if (initialToken is! ApiSuccess<String>) throw StateError('Unreachable API result.');
    var result = await request(initialToken.data);
    if (result is ApiFailure && result.status == 401) {
      final refreshed = await _acquireToken(forceRefresh: true);
      if (refreshed is ApiSuccess<String>) {
        result = await request(refreshed.data);
      }
    }
    return result;
  }

  Future<ApiResult<Map<String, dynamic>>> _authedDelete(String path) async {
    Future<ApiResult<Map<String, dynamic>>> request(String idToken) =>
        _client.deleteJson(path, idToken: idToken);
    final initialToken = await _acquireToken(forceRefresh: false);
    if (initialToken is ApiFailure) return initialToken;
    if (initialToken is! ApiSuccess<String>) throw StateError('Unreachable API result.');
    var result = await request(initialToken.data);
    if (result is ApiFailure && result.status == 401) {
      final refreshed = await _acquireToken(forceRefresh: true);
      if (refreshed is ApiSuccess<String>) {
        result = await request(refreshed.data);
      }
    }
    return result;
  }

  Future<ApiResult<AiChatReply>> sendMessage({
    required String question,
    required String language,
    required AiChatMode mode,
    String? courseId,
    String? lessonId,
    String? contentVersion,
    String? sessionId,
    List<AiHistoryMessage> history = const [],
  }) async {
    final body = <String, dynamic>{
      'question': question,
      'language': language,
      'mode': mode == AiChatMode.course ? 'course' : 'general',
      'history': history.map((message) => message.toJson()).toList(),
    };
    if (courseId != null && courseId.isNotEmpty) body['courseId'] = courseId;
    if (lessonId != null && lessonId.isNotEmpty) body['lessonId'] = lessonId;
    if (contentVersion != null && contentVersion.isNotEmpty) body['contentVersion'] = contentVersion;
    if (sessionId != null && sessionId.isNotEmpty) body['sessionId'] = sessionId;

    final result = await _authedPost('invokeAi', body);
    if (result is ApiSuccess<Map<String, dynamic>>) {
      try {
        return ApiSuccess(AiChatReply.fromJson(result.data));
      } catch (_) {
        return const ApiFailure('UNEXPECTED_RESPONSE', 'Unexpected response from the backend.', 200);
      }
    }
    if (result is ApiFailure) return result;
    throw StateError('Unreachable API result.');
  }

  Future<ApiResult<List<AiSessionSummary>>> listSessions() async {
    final result = await _authedGet('aiSessions');
    if (result is ApiSuccess<Map<String, dynamic>>) {
      try {
        final raw = result.data['sessions'];
        final sessions = raw is List
            ? raw.whereType<Map<String, dynamic>>().map(AiSessionSummary.fromJson).toList(growable: false)
            : <AiSessionSummary>[];
        return ApiSuccess(sessions);
      } catch (_) {
        return const ApiFailure('UNEXPECTED_RESPONSE', 'Unexpected response from the backend.', 200);
      }
    }
    if (result is ApiFailure) return result;
    throw StateError('Unreachable API result.');
  }

  Future<ApiResult<AiSessionSummary>> createSession({String? title}) async {
    final result = await _authedPost('aiSessions', {if (title != null && title.isNotEmpty) 'title': title});
    if (result is ApiSuccess<Map<String, dynamic>>) {
      try {
        final session = result.data['session'];
        if (session is! Map<String, dynamic>) {
          return const ApiFailure('UNEXPECTED_RESPONSE', 'Unexpected response from the backend.', 200);
        }
        return ApiSuccess(AiSessionSummary.fromJson(session));
      } catch (_) {
        return const ApiFailure('UNEXPECTED_RESPONSE', 'Unexpected response from the backend.', 200);
      }
    }
    if (result is ApiFailure) return result;
    throw StateError('Unreachable API result.');
  }

  Future<ApiResult<({AiSessionSummary session, List<AiStoredMessage> messages})>> getSession(String sessionId) async {
    final result = await _authedGet('aiSessions?sessionId=${Uri.encodeQueryComponent(sessionId)}');
    if (result is ApiSuccess<Map<String, dynamic>>) {
      try {
        final session = result.data['session'];
        final rawMessages = result.data['messages'];
        if (session is! Map<String, dynamic>) {
          return const ApiFailure('UNEXPECTED_RESPONSE', 'Unexpected response from the backend.', 200);
        }
        final messages = rawMessages is List
            ? rawMessages.whereType<Map<String, dynamic>>().map(AiStoredMessage.fromJson).toList(growable: false)
            : <AiStoredMessage>[];
        return ApiSuccess((session: AiSessionSummary.fromJson(session), messages: messages));
      } catch (_) {
        return const ApiFailure('UNEXPECTED_RESPONSE', 'Unexpected response from the backend.', 200);
      }
    }
    if (result is ApiFailure) return result;
    throw StateError('Unreachable API result.');
  }

  Future<ApiResult<void>> deleteSession(String sessionId) async {
    final result = await _authedDelete('aiSessions?sessionId=${Uri.encodeQueryComponent(sessionId)}');
    if (result is ApiSuccess<Map<String, dynamic>>) return const ApiSuccess(null);
    if (result is ApiFailure) return result;
    throw StateError('Unreachable API result.');
  }
}
