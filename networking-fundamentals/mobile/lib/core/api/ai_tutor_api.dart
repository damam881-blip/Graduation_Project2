import 'package:firebase_auth/firebase_auth.dart';

import 'api_client.dart';

/// Sends authenticated requests to the Admin-only AI tutor preview.
class AiTutorApi {
  AiTutorApi({FirebaseAuth? auth, ApiClient? client})
    : _auth = auth ?? FirebaseAuth.instance,
      _client = client ?? ApiClient();

  final FirebaseAuth _auth;
  final ApiClient _client;

  static const Duration requestTimeout = Duration(seconds: 260);

  /// Sends one question and returns the preview response data.
  Future<ApiResult<Map<String, dynamic>>> ask({
    required String question,
    required String language,
    required String contentVersion,
    String? courseId,
    String? lessonId,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      return const ApiFailure(
        'UNAUTHENTICATED',
        'Sign in before using the AI tutor.',
        401,
      );
    }

    try {
      var token = await user.getIdToken(true);

      if (token == null) {
        return const ApiFailure(
          'INVALID_TOKEN',
          'The authentication token is unavailable.',
          401,
        );
      }

      var result = await _send(
        token,
        question: question,
        language: language,
        contentVersion: contentVersion,
        courseId: courseId,
        lessonId: lessonId,
      );

      if (result is ApiFailure && result.status == 401) {
        token = await user.getIdToken(true);

        if (token != null) {
          result = await _send(
            token,
            question: question,
            language: language,
            contentVersion: contentVersion,
            courseId: courseId,
            lessonId: lessonId,
          );
        }
      }

      return result;
    } catch (_) {
      return const ApiFailure(
        'AUTH_ERROR',
        'Unable to prepare the authenticated AI request.',
        0,
      );
    }
  }

  Future<ApiResult<Map<String, dynamic>>> _send(
    String token, {
    required String question,
    required String language,
    required String contentVersion,
    String? courseId,
    String? lessonId,
  }) {
    return _client.postJson(
      'aiTutorPreview',
      idToken: token,
      timeout: requestTimeout,
      body: {
        'question': question,
        'language': language,
        'contentVersion': contentVersion,
        if (courseId != null && courseId.isNotEmpty) 'courseId': courseId,
        if (lessonId != null && lessonId.isNotEmpty) 'lessonId': lessonId,
      },
    );
  }
}
