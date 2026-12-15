import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../content/data/content_cache.dart';

/// Removes account-scoped local state before the Auth session ends.
///
/// Public approved lesson content is deliberately kept: it contains no private
/// user data and remains useful offline for guests. Firestore's persisted
/// cache, which may contain the signed-in user's profile/progress documents,
/// is cleared first so a later account cannot read it.
class SessionCleanup {
  SessionCleanup._();

  static Future<bool> signOutAndClear() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      await SqliteContentCacheStore().clearAccount(uid);
    }

    try {
      await FirebaseFirestore.instance.clearPersistence();
    } catch (_) {
      // Persistence may be disabled or unavailable; Auth sign-out still runs.
    }

    try {
      await FirebaseAuth.instance.signOut();
      return true;
    } catch (_) {
      return false;
    }
  }
}
