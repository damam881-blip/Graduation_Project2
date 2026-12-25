import 'package:firebase_auth/firebase_auth.dart';

import 'api_client.dart';
import 'assessment_models.dart';

/// Obtains the Firebase ID token for an assessment request.
///
/// [forceRefresh] is false for the initial request (current/cached token) and
/// true only for the single HTTP 401 retry.
typedef AssessmentTokenProvider = Future<ApiResult<String>> Function({
  required bool forceRefresh,
});

/// The six N4 assessment/progress operations
/// (backend/docs/api-contract.md section 9).
///
/// The initial call uses the current/cached Firebase ID token. On an HTTP 401
/// the token is force-refreshed exactly once and the original request is
/// retried once with identical method, body/query, and idempotency key. The
/// client and token provider are injectable so the service can be tested
/// without live Firebase or network access.
class AssessmentApi {
  AssessmentApi({
    ApiClient? client,
    FirebaseAuth? auth,
    AssessmentTokenProvider? tokenProvider,
  }) : _client = client ?? ApiClient(),
       _tokenProvider =
           tokenProvider ??
           (({required bool forceRefresh}) =>
               defaultTokenProvider(forceRefresh: forceRefresh, auth: auth));

  static Future<ApiResult<String>> defaultTokenProvider({
    required bool forceRefresh,
    FirebaseAuth? auth,
  }) async {
    try {
      final user = (auth ?? FirebaseAuth.instance).currentUser;
      if (user == null) {
        return const ApiFailure('UNAUTHENTICATED', 'No signed-in user.', 401);
      }
      final token = forceRefresh
          ? await user.getIdToken(true)
          : await user.getIdToken();
      if (token == null) {
        return const ApiFailure(
          'INVALID_TOKEN',
          'The authentication token is unavailable.',
          401,
        );
      }
      return ApiSuccess(token);
    } catch (_) {
      return const ApiFailure(
        'INVALID_TOKEN',
        'The authentication token is unavailable.',
        401,
      );
    }
  }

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

  Future<ApiResult<Map<String, dynamic>>> _withAuth(
    Future<ApiResult<Map<String, dynamic>>> Function(String idToken) request,
  ) async {
    final initialToken = await _acquireToken(forceRefresh: false);
    if (initialToken is ApiFailure) {
      return initialToken;
    }
    if (initialToken is! ApiSuccess<String>) {
      throw StateError('Unreachable API result.');
    }
    var result = await request(initialToken.data);
    if (result is ApiFailure && result.status == 401) {
      final refreshedToken = await _acquireToken(forceRefresh: true);
      if (refreshedToken is ApiSuccess<String>) {
        result = await request(refreshedToken.data);
      }
    }
    return result;
  }

  Future<ApiResult<Map<String, dynamic>>> _postWithAuth(
    String path,
    Map<String, dynamic> body,
  ) {
    return _withAuth(
      (idToken) => _client.postJson(path, idToken: idToken, body: body),
    );
  }

  Future<ApiResult<Map<String, dynamic>>> _getWithAuth(
    String path,
    Map<String, String>? query,
  ) {
    return _withAuth(
      (idToken) => _client.getJson(path, idToken: idToken, query: query),
    );
  }

  ApiResult<T> _mapResult<T>(
    ApiResult<Map<String, dynamic>> result,
    T Function(Map<String, dynamic>) parse,
  ) {
    if (result is ApiSuccess<Map<String, dynamic>>) {
      try {
        return ApiSuccess(parse(result.data));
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

  Future<ApiResult<CheckpointAnswerResponse>> submitCheckpointAnswer({
    required String checkpointId,
    required String lessonId,
    required String selectedOptionId,
    required String idempotencyKey,
  }) async {
    final body = CheckpointAnswerRequest(
      checkpointId: checkpointId,
      lessonId: lessonId,
      selectedOptionId: selectedOptionId,
      idempotencyKey: idempotencyKey,
    ).toJson();
    final result = await _postWithAuth('submitCheckpointAnswer', body);
    return _mapResult(result, CheckpointAnswerResponse.fromJson);
  }

  Future<ApiResult<QuizStartResponse>> startQuiz({
    required String quizId,
    required String idempotencyKey,
  }) async {
    final body = QuizStartRequest(
      quizId: quizId,
      idempotencyKey: idempotencyKey,
    ).toJson();
    final result = await _postWithAuth('startQuiz', body);
    return _mapResult(result, QuizStartResponse.fromJson);
  }

  Future<ApiResult<QuizStatusResponse>> getQuizStatus({
    required String quizId,
    String? questionIndex,
  }) async {
    final query = <String, String>{'quizId': quizId};
    if (questionIndex != null) {
      query['questionIndex'] = questionIndex;
    }
    final result = await _getWithAuth('getQuizStatus', query);
    return _mapResult(result, QuizStatusResponse.fromJson);
  }

  Future<ApiResult<AnswerSaveResponse>> saveQuizAnswer({
    required String attemptId,
    required String questionId,
    required String selectedOptionId,
    required int expectedRevision,
    required String idempotencyKey,
  }) async {
    final body = AnswerSaveRequest(
      attemptId: attemptId,
      questionId: questionId,
      selectedOptionId: selectedOptionId,
      expectedRevision: expectedRevision,
      idempotencyKey: idempotencyKey,
    ).toJson();
    final result = await _postWithAuth('saveQuizAnswer', body);
    return _mapResult(result, AnswerSaveResponse.fromJson);
  }

  Future<ApiResult<FinishQuizResponse>> finishQuiz({
    required String attemptId,
    required String idempotencyKey,
  }) async {
    final body = FinishQuizRequest(
      attemptId: attemptId,
      idempotencyKey: idempotencyKey,
    ).toJson();
    final result = await _postWithAuth('finishQuiz', body);
    return _mapResult(result, FinishQuizResponse.fromJson);
  }

  Future<ApiResult<StudentProgressResponse>> getStudentProgress() async {
    final result = await _getWithAuth('getStudentProgress', null);
    return _mapResult(result, StudentProgressResponse.fromJson);
  }
}
