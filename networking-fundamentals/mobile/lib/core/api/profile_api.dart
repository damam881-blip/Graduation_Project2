import 'package:firebase_auth/firebase_auth.dart';

import 'api_client.dart';

/// `POST /profile` — creates `users/{uid}` on the backend (api-contract.md §5.5).
///
/// Safe to retry: the endpoint is idempotent per user.
class ProfileApi {
  ProfileApi._();

  static final ApiClient _client = ApiClient();

  /// Provisions the signed-in user's profile.
  ///
  /// The ID token is force-refreshed first: right after
  /// `updateDisplayName()` the cached token still lacks the `name` claim, and
  /// the backend derives `displayName` from that claim. On success the token
  /// is force-refreshed again so a first-time profile provisioning's new
  /// `role: student` custom claim is present on subsequent API calls.
  ///
  /// On `401` the token is refreshed once more and the call is retried, as the
  /// client contract requires.
  static Future<ApiResult<Map<String, dynamic>>> provision() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const ApiFailure('UNAUTHENTICATED', 'No signed-in user.', 401);
    }

    final token = await user.getIdToken(true);

    if (token == null) {
      return const ApiFailure(
        'INVALID_TOKEN',
        'The authentication token is unavailable.',
        401,
      );
    }

    var result = await _client.postJson('profile', idToken: token);

    if (result is ApiFailure && result.status == 401) {
      final refreshed = await user.getIdToken(true);

      if (refreshed != null) {
        result = await _client.postJson('profile', idToken: refreshed);
      }
    }

    if (result is ApiSuccess<Map<String, dynamic>>) {
      // First-time provisioning may have assigned the trusted student role
      // claim; refresh so later authorized calls carry it in the ID token.
      await user.getIdToken(true);
    }

    return result;
  }
}
