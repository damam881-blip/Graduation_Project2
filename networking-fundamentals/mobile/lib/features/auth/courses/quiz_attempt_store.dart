import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Whether a quiz attempt belongs to a lesson or is a course final quiz.
///
/// The serialized values match the backend quiz document `type` field.
enum QuizType {
  lesson('lesson'),
  finalQuiz('final');

  const QuizType(this.wireValue);

  final String wireValue;

  static QuizType? fromWireValue(Object? value) {
    for (final type in QuizType.values) {
      if (type.wireValue == value) {
        return type;
      }
    }
    return null;
  }
}

/// Recovery metadata for one user's quiz attempt.
///
/// Deliberately stores no answers, revisions, correctness, grades or pass/fail
/// state. Those are server-owned; an unsaved local selection must never look
/// acknowledged after an app restart.
class QuizAttemptRecord {
  const QuizAttemptRecord({
    required this.uid,
    required this.attemptId,
    required this.quizId,
    required this.quizType,
    required this.questionCount,
    required this.lastViewedIndex,
  });

  static const int schemaVersion = 1;

  final String uid;
  final String attemptId;
  final String quizId;
  final QuizType quizType;
  final int questionCount;
  final int lastViewedIndex;

  bool get isValid {
    return uid.trim().isNotEmpty &&
        attemptId.trim().isNotEmpty &&
        quizId.trim().isNotEmpty &&
        questionCount > 0 &&
        lastViewedIndex >= 0 &&
        lastViewedIndex < questionCount;
  }

  QuizAttemptRecord copyWith({int? lastViewedIndex}) {
    return QuizAttemptRecord(
      uid: uid,
      attemptId: attemptId,
      quizId: quizId,
      quizType: quizType,
      questionCount: questionCount,
      lastViewedIndex: lastViewedIndex ?? this.lastViewedIndex,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': schemaVersion,
      'uid': uid,
      'attemptId': attemptId,
      'quizId': quizId,
      'quizType': quizType.wireValue,
      'questionCount': questionCount,
      'lastViewedIndex': lastViewedIndex,
    };
  }

  static QuizAttemptRecord? fromJson(
    Object? value, {
    required String expectedUid,
    required String expectedQuizId,
  }) {
    if (value is! Map) {
      return null;
    }
    if (value['version'] != schemaVersion) {
      return null;
    }

    final uid = value['uid'];
    final attemptId = value['attemptId'];
    final quizId = value['quizId'];
    final quizType = QuizType.fromWireValue(value['quizType']);
    final questionCount = value['questionCount'];
    final lastViewedIndex = value['lastViewedIndex'];

    if (uid is! String ||
        attemptId is! String ||
        quizId is! String ||
        questionCount is! int ||
        lastViewedIndex is! int ||
        quizType == null) {
      return null;
    }

    final record = QuizAttemptRecord(
      uid: uid,
      attemptId: attemptId,
      quizId: quizId,
      quizType: quizType,
      questionCount: questionCount,
      lastViewedIndex: lastViewedIndex,
    );

    if (!record.isValid) {
      return null;
    }
    if (uid != expectedUid || quizId != expectedQuizId) {
      return null;
    }
    return record;
  }
}

/// Minimal key-value surface around `SharedPreferencesAsync`, injectable so
/// tests can exercise persistence and failure paths without platform channels.
abstract class QuizAttemptStorage {
  Future<String?> readString(String key);

  Future<void> writeString(String key, String value);

  Future<void> remove(String key);

  Future<Set<String>> keys();
}

class SharedPreferencesQuizAttemptStorage implements QuizAttemptStorage {
  SharedPreferencesQuizAttemptStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> readString(String key) => _preferences.getString(key);

  @override
  Future<void> writeString(String key, String value) =>
      _preferences.setString(key, value);

  @override
  Future<void> remove(String key) => _preferences.remove(key);

  @override
  Future<Set<String>> keys() => _preferences.getKeys();
}

/// Best-effort recovery store keyed by `(uid, quizId)`.
///
/// Persistence is a convenience, never a source of truth: writes and deletes
/// swallow platform errors, and unreadable/corrupt records are treated as
/// absent so the quiz screen falls back to the server.
class QuizAttemptStore {
  QuizAttemptStore({QuizAttemptStorage? storage})
    : _storage = storage ?? SharedPreferencesQuizAttemptStorage();

  static const String _prefix = 'quizRecovery.v1';

  final QuizAttemptStorage _storage;

  Future<QuizAttemptRecord?> read({
    required String uid,
    required String quizId,
  }) async {
    if (uid.trim().isEmpty || quizId.trim().isEmpty) {
      return null;
    }

    final key = _key(uid, quizId);
    try {
      final raw = await _storage.readString(key);
      if (raw == null) {
        return null;
      }
      final record = QuizAttemptRecord.fromJson(
        jsonDecode(raw),
        expectedUid: uid,
        expectedQuizId: quizId,
      );
      if (record == null) {
        await _removeBestEffort(key);
        return null;
      }
      return record;
    } catch (_) {
      return null;
    }
  }

  /// Persists recovery metadata. Failures are intentionally ignored.
  Future<void> write(QuizAttemptRecord record) async {
    if (!record.isValid) {
      return;
    }
    try {
      await _storage.writeString(
        _key(record.uid, record.quizId),
        jsonEncode(record.toJson()),
      );
    } catch (_) {
      // The server remains authoritative; a failed write must not break the UI.
    }
  }

  /// Removes one quiz's recovery metadata. Failures are ignored.
  Future<void> clear({required String uid, required String quizId}) async {
    if (uid.trim().isEmpty || quizId.trim().isEmpty) {
      return;
    }
    await _removeBestEffort(_key(uid, quizId));
  }

  /// Removes every quiz recovery record belonging to [uid].
  Future<void> clearUser(String uid) async {
    if (uid.trim().isEmpty) {
      return;
    }

    final userPrefix = '$_prefix.${_encode(uid)}.';
    try {
      final allKeys = await _storage.keys();
      for (final key in allKeys) {
        if (key.startsWith(userPrefix)) {
          await _removeBestEffort(key);
        }
      }
    } catch (_) {
      // Best effort: sign-out must still proceed.
    }
  }

  Future<void> _removeBestEffort(String key) async {
    try {
      await _storage.remove(key);
    } catch (_) {
      // Best effort.
    }
  }

  String _key(String uid, String quizId) {
    return '$_prefix.${_encode(uid)}.${_encode(quizId)}';
  }

  static String _encode(String value) {
    return base64Url.encode(utf8.encode(value)).replaceAll('=', '');
  }
}
