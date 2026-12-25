import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../content/data/content_cache.dart';
import 'courses/ai_chat_session.dart';
import 'courses/quiz_attempt_store.dart';

/// Removes account-scoped local state before the Auth session ends.
///
/// Public approved lesson content is deliberately kept: it contains no private
/// user data and remains useful offline for guests. Firestore's persisted
/// cache, which may contain the signed-in user's profile/progress documents,
/// is cleared first so a later account cannot read it.
class SessionCleanup {
  SessionCleanup._();

  /// Signs out the current user and clears account-scoped local state first.
  ///
  /// The optional parameters are test seams; production callers pass none and
  /// get the real Firebase Auth/Firestore/cache/quiz store implementations.
  static Future<bool> signOutAndClear({
    FirebaseAuth? auth,
    Future<void> Function()? clearFirestorePersistence,
    Future<void> Function()? signOut,
    ContentCacheStore? contentCacheStore,
    QuizAttemptStore? quizAttemptStore,
    AiChatSession? aiChatSession,
  }) async {
    final resolvedAuth = auth ?? FirebaseAuth.instance;
    // AI tutor chat history is session-only in memory; always drop it so a
    // later account on this device cannot see the previous user's messages.
    (aiChatSession ?? AiChatSession.instance).clear();
    final uid = resolvedAuth.currentUser?.uid;
    if (uid != null) {
      await (contentCacheStore ?? SqliteContentCacheStore()).clearAccount(uid);
      await (quizAttemptStore ?? QuizAttemptStore()).clearUser(uid);
    }

    try {
      if (clearFirestorePersistence != null) {
        await clearFirestorePersistence();
      } else {
        await FirebaseFirestore.instance.clearPersistence();
      }
    } catch (_) {
      // Persistence may be disabled or unavailable; Auth sign-out still runs.
    }

    try {
      if (signOut != null) {
        await signOut();
      } else {
        await resolvedAuth.signOut();
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
