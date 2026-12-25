import 'package:firebase_auth/firebase_auth.dart';

import 'ai_models.dart';
import 'api_client.dart';
import 'assessment_api.dart';

/// Client for the trusted backend AI proxy (`invokeAi`).
///
/// Uses the same single force-refresh retry on HTTP 401 as the N4 assessment
/// client. It never talks to the FastAPI service directly and never sends or
/// stores chat history anywhere except the request body supplied by the
/// caller (session-only UI state).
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

  Future<ApiResult<AiChatReply>> sendMessage({
    required String question,
    required String language,
    required AiChatMode mode,
    String? courseId,
    String? lessonId,
    String? contentVersion,
    List<AiHistoryMessage> history = const [],
  }) async {
    final body = <String, dynamic>{
      'question': question,
      'language': language,
      'mode': mode == AiChatMode.course ? 'course' : 'general',
      'history': history.map((message) => message.toJson()).toList(),
    };
    if (courseId != null && courseId.isNotEmpty) {
      body['courseId'] = courseId;
    }
    if (lessonId != null && lessonId.isNotEmpty) {
      body['lessonId'] = lessonId;
    }
    if (contentVersion != null && contentVersion.isNotEmpty) {
      body['contentVersion'] = contentVersion;
    }

    Future<ApiResult<Map<String, dynamic>>> request(String idToken) =>
        _client.postJson('invokeAi', idToken: idToken, body: body);

    final initialToken = await _acquireToken(forceRefresh: false);
    if (initialToken is ApiFailure) {
      return initialToken;
    }
    if (initialToken is! ApiSuccess<String>) {
      throw StateError('Unreachable API result.');
    }

    var result = await request(initialToken.data);
    if (result is ApiFailure && result.status == 401) {
      final refreshed = await _acquireToken(forceRefresh: true);
      if (refreshed is ApiSuccess<String>) {
        result = await request(refreshed.data);
      }
    }

    if (result is ApiSuccess<Map<String, dynamic>>) {
      try {
        return ApiSuccess(AiChatReply.fromJson(result.data));
      } on FormatException {
        return const ApiFailure(
          'UNEXPECTED_RESPONSE',
          'Unexpected response from the backend.',
          200,
        );
      } on TypeError {
        return const ApiFailure(
          'UNEXPECTED_RESPONSE',
          'Unexpected response from the backend.',
          200,
        );
      }
    }
    if (result is ApiFailure) {
      return result;
    }
    throw StateError('Unreachable API result.');
  }
}
