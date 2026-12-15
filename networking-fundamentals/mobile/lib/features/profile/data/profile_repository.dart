import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../domain/user_profile.dart';

/// Why a profile read or update failed.
class ProfileFailure implements Exception {
  const ProfileFailure(this.code, this.message);

  static const String unauthenticated = 'PROFILE_UNAUTHENTICATED';
  static const String missing = 'PROFILE_MISSING';
  static const String offline = 'PROFILE_OFFLINE';
  static const String unavailable = 'PROFILE_UNAVAILABLE';
  static const String invalid = 'PROFILE_INVALID';

  final String code;
  final String message;

  bool get isOffline => code == offline;
  bool get isMissing => code == missing;
  bool get isInvalid => code == invalid;

  @override
  String toString() => 'ProfileFailure($code): $message';
}

/// The profile operations the UI needs. Tests provide their own implementation.
abstract class ProfileDataSource {
  Future<UserProfile> fetch();

  Future<UserProfile> updateProfile({
    required String displayName,
    required String preferredLanguage,
  });

  Future<UserProfile> updatePreferredLanguage(String languageCode);
}

/// Reads and updates the owner profile through the client SDK.
///
/// `users/{uid}` is readable by its owner and the owner may update only
/// `displayName` and `preferredLanguage` (`backend/firestore.rules`). No
/// server endpoint is invented for these fields.
class ProfileRepository implements ProfileDataSource {
  ProfileRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestoreOverride = firestore,
      _authOverride = auth;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  String get _uid {
    final uid = _auth.currentUser?.uid;

    if (uid == null || uid.isEmpty) {
      throw const ProfileFailure(
        ProfileFailure.unauthenticated,
        'Sign in to load your profile.',
      );
    }

    return uid;
  }

  @override
  Future<UserProfile> fetch() async {
    final uid = _uid;

    try {
      final snapshot = await _firestore.doc('users/$uid').get();

      if (!snapshot.exists) {
        throw const ProfileFailure(
          ProfileFailure.missing,
          'Your profile is not available yet. Sign in again to sync it.',
        );
      }

      return UserProfile.fromDocument(uid, snapshot.data() ?? const {});
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<UserProfile> updatePreferredLanguage(String languageCode) async {
    if (languageCode != 'en' && languageCode != 'ar') {
      throw const ProfileFailure(
        ProfileFailure.invalid,
        'Unsupported language.',
      );
    }

    return _update({'preferredLanguage': languageCode});
  }

  @override
  Future<UserProfile> updateProfile({
    required String displayName,
    required String preferredLanguage,
  }) async {
    final trimmed = displayName.trim();

    if (trimmed.isEmpty || trimmed.length > 80) {
      throw const ProfileFailure(
        ProfileFailure.invalid,
        'Display name must be between 1 and 80 characters.',
      );
    }

    if (preferredLanguage != 'en' && preferredLanguage != 'ar') {
      throw const ProfileFailure(
        ProfileFailure.invalid,
        'Unsupported language.',
      );
    }

    return _update({
      'displayName': trimmed,
      'preferredLanguage': preferredLanguage,
    });
  }

  Future<UserProfile> _update(Map<String, dynamic> values) async {
    final uid = _uid;
    final reference = _firestore.doc('users/$uid');

    try {
      await reference.update(values);
      final snapshot = await reference.get();

      if (!snapshot.exists) {
        throw const ProfileFailure(
          ProfileFailure.missing,
          'Your profile is not available yet.',
        );
      }

      return UserProfile.fromDocument(uid, snapshot.data() ?? const {});
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  ProfileFailure _mapError(FirebaseException error) {
    switch (error.code) {
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return const ProfileFailure(
          ProfileFailure.offline,
          'You are offline. Reconnect to load your profile.',
        );
      case 'permission-denied':
        return const ProfileFailure(
          ProfileFailure.unavailable,
          'This profile cannot be read or updated by the signed-in account.',
        );
      default:
        return ProfileFailure(
          ProfileFailure.unavailable,
          error.message ?? 'Your profile could not be loaded.',
        );
    }
  }
}
