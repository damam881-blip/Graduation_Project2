import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/firebase/firebase_bootstrap.dart';

/// One Firestore document returned by [ContentSource].
class ContentDocument {
  const ContentDocument({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;
}

/// Transport failure with a stable code the repository can classify.
class ContentSourceException implements Exception {
  const ContentSourceException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'ContentSourceException($code): $message';
}

/// The narrow read surface the content repository needs.
///
/// Keeping it separate from `cloud_firestore` makes offline/version behaviour
/// testable without a running Firebase emulator.
abstract class ContentSource {
  Future<Map<String, dynamic>?> readPointer();

  Future<Map<String, dynamic>?> readVersion(String contentVersion);

  Future<List<ContentDocument>> readCourses(String contentVersion);

  Future<List<ContentDocument>> readLessons(
    String contentVersion,
    String courseId,
  );

  Future<ContentDocument?> readLesson(
    String contentVersion,
    String courseId,
    String lessonId,
  );

  Future<Map<String, dynamic>?> readCourseProgress(String uid, String courseId);
}

/// Firestore implementation of [ContentSource].
///
/// The Firestore handle is resolved lazily so constructing the source (and the
/// repository that owns it) never touches Firebase, which keeps widget tests
/// independent of a running emulator.
class FirestoreContentSource implements ContentSource {
  FirestoreContentSource({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  Future<Map<String, dynamic>?> readPointer() async {
    final snapshot = await _guard(
      'get system/publishedContentVersion',
      () => _firestore.doc('system/publishedContentVersion').get(),
    );
    return snapshot.data();
  }

  @override
  Future<Map<String, dynamic>?> readVersion(String contentVersion) async {
    final snapshot = await _guard(
      'get contentVersions/$contentVersion',
      () => _firestore.doc('contentVersions/$contentVersion').get(),
    );
    return snapshot.data();
  }

  @override
  Future<List<ContentDocument>> readCourses(String contentVersion) async {
    final snapshot = await _guard(
      'list contentVersions/$contentVersion/courses orderBy order',
      () => _firestore
          .collection('contentVersions/$contentVersion/courses')
          .orderBy('order')
          .get(),
    );

    return snapshot.docs
        .map((doc) => ContentDocument(id: doc.id, data: doc.data()))
        .toList(growable: false);
  }

  @override
  Future<List<ContentDocument>> readLessons(
    String contentVersion,
    String courseId,
  ) async {
    final snapshot = await _guard(
      'list contentVersions/$contentVersion/courses/$courseId/lessons orderBy order',
      () => _firestore
          .collection(
            'contentVersions/$contentVersion/courses/$courseId/lessons',
          )
          .orderBy('order')
          .get(),
    );

    return snapshot.docs
        .map((doc) => ContentDocument(id: doc.id, data: doc.data()))
        .toList(growable: false);
  }

  @override
  Future<ContentDocument?> readLesson(
    String contentVersion,
    String courseId,
    String lessonId,
  ) async {
    final snapshot = await _guard(
      'get contentVersions/$contentVersion/courses/$courseId/lessons/$lessonId',
      () => _firestore
          .doc(
            'contentVersions/$contentVersion/courses/$courseId/'
            'lessons/$lessonId',
          )
          .get(),
    );

    if (!snapshot.exists) {
      return null;
    }

    return ContentDocument(id: snapshot.id, data: snapshot.data() ?? const {});
  }

  @override
  Future<Map<String, dynamic>?> readCourseProgress(
    String uid,
    String courseId,
  ) async {
    final snapshot = await _guard(
      'get users/$uid/courseProgress/$courseId',
      () => _firestore.doc('users/$uid/courseProgress/$courseId').get(),
    );
    return snapshot.data();
  }

  Future<T> _guard<T>(String operation, Future<T> Function() read) async {
    if (kDebugMode) {
      debugPrint(
        '[content-read] start operation="$operation" '
        'host=${FirebaseBootstrap.emulatorHost}:'
        '${FirebaseBootstrap.firestorePort} '
        'automaticHostMapping=${FirebaseBootstrap.automaticHostMapping}',
      );
    }

    try {
      final result = await read();
      if (kDebugMode) {
        debugPrint('[content-read] success operation="$operation"');
      }
      return result;
    } on FirebaseException catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[content-read] firebase-error operation="$operation" '
          'plugin=${error.plugin} code=${error.code} '
          'message=${_redact(error.message ?? "no message")}',
        );
      }
      throw ContentSourceException(
        error.code,
        error.message ?? 'Firestore read failed.',
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[content-read] unexpected-error operation="$operation" '
          'type=${error.runtimeType} message=${_redact(error.toString())}',
        );
      }
      rethrow;
    }
  }

  String _redact(String value) => value.replaceAll(
    RegExp(
      r'(authorization|token|api[_-]?key)\s*[:=]\s*\S+',
      caseSensitive: false,
    ),
    r'$1=[REDACTED]',
  );
}
