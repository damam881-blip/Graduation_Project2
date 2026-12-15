/// Client-visible profile stored at `users/{uid}`.
///
/// The fields mirror the N2 schema. `role` and `status` are server-owned and
/// are displayed read-only; the owner may update only `displayName` and
/// `preferredLanguage` through Firestore rules.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.preferredLanguage,
    required this.role,
    required this.status,
  });

  factory UserProfile.fromDocument(String uid, Map<String, dynamic> data) {
    final rawName = data['displayName'];
    final rawEmail = data['email'];

    return UserProfile(
      uid: data['uid'] as String? ?? uid,
      email: rawEmail is String && rawEmail.trim().isNotEmpty
          ? rawEmail.trim()
          : null,
      displayName: rawName is String && rawName.trim().isNotEmpty
          ? rawName.trim()
          : null,
      preferredLanguage: data['preferredLanguage'] == 'ar' ? 'ar' : 'en',
      role: data['role'] == 'admin' ? 'admin' : 'student',
      status: data['status'] == 'disabled'
          ? 'disabled'
          : data['status'] == 'deleted'
          ? 'deleted'
          : 'active',
    );
  }

  final String uid;
  final String? email;
  final String? displayName;
  final String preferredLanguage;
  final String role;
  final String status;

  bool get isActive => status == 'active';

  /// Two-letter initials derived from the real display name.
  String get initials {
    final name = displayName?.trim() ?? '';

    if (name.isEmpty) {
      return '?';
    }

    final parts = name.split(RegExp(r'\s+'));
    final first = parts.first.substring(0, 1);
    final last = parts.length > 1 ? parts.last.substring(0, 1) : '';

    return '$first$last'.toUpperCase();
  }

  String get resolvedName {
    final name = displayName?.trim() ?? '';
    return name.isEmpty ? 'Learner' : name;
  }
}
