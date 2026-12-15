import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../core/network/local_asset_config.dart';
import '../domain/content_models.dart';
import 'content_cache.dart';
import 'content_source.dart';

/// Why a content read failed. The UI branches on [code], never on a message.
class ContentFailure implements Exception {
  const ContentFailure(this.code, this.message);

  /// `permission-denied` on a lesson or quiz path: the course is locked.
  static const String locked = 'CONTENT_LOCKED';

  /// Pointer or version document is missing/unsupported: fail closed.
  static const String unavailable = 'CONTENT_UNAVAILABLE';

  /// Transport failure; serve the cached copy and revalidate later.
  static const String offline = 'CONTENT_OFFLINE';

  final String code;
  final String message;

  bool get isLocked => code == locked;
  bool get isOffline => code == offline;

  @override
  String toString() => 'ContentFailure($code): $message';
}

/// Reads approved content directly with the client SDK (decision D-09).
///
/// Online reads follow the exact sequence of `backend/docs/content-read-n3.md`:
/// pointer -> version document -> ordered children. Published lesson and catalog
/// payloads are mirrored into an on-device cache so an approved lesson stays
/// readable after the app is closed or the device goes offline.
///
/// The cache is keyed by content version and never stores profile, progress or
/// assessment data. Unlock decisions are cached per account id, so switching
/// accounts cannot reveal another account's unlocked courses.
class ContentRepository {
  ContentRepository({
    ContentSource? source,
    ContentCacheStore? cache,
    this.auth,
    @visibleForTesting this.offlineOverride = false,
  }) : _source = source ?? FirestoreContentSource(),
       _cache = cache ?? SharedPreferencesContentCacheStore();

  static const int _supportedFormatVersion = 1;
  static const int _maxCourses = 6;

  final ContentSource _source;
  final ContentCacheStore _cache;

  /// Injectable for tests; production uses [FirebaseAuth.instance].
  final FirebaseAuth? auth;

  /// Forces the offline path in tests. Production code never sets this.
  final bool offlineOverride;

  final Map<String, List<CourseSummary>> _catalogCache = {};
  final Map<String, List<LessonSummary>> _lessonListCache = {};
  final Map<String, LessonContent> _lessonCache = {};

  /// Resolves the active version and returns the six-course catalog.
  ///
  /// When the network is unavailable the last published catalog is served from
  /// the on-device cache. Nothing falls back to sample or fixture content.
  Future<VersionedContent<CourseSummary>> fetchCatalog() async {
    final active = await _activeVersion();
    if (kDebugMode) {
      debugPrint(
        '[content-catalog] active version=${active.contentVersion} '
        'format=${active.formatVersion}',
      );
    }

    final memory = _catalogCache[active.contentVersion];
    if (memory != null) {
      return VersionedContent(
        contentVersion: active.contentVersion,
        formatVersion: active.formatVersion,
        items: memory,
      );
    }

    final key = _catalogKey(active.contentVersion);

    try {
      final documents = await _source.readCourses(active.contentVersion);
      if (kDebugMode) {
        debugPrint('[content-catalog] received documents=${documents.length}');
      }
      late final String encodedDocuments;
      try {
        encodedDocuments = _encodeDocuments(documents);
      } catch (error) {
        if (kDebugMode) {
          debugPrint(
            '[content-catalog] serialization-error '
            'type=${error.runtimeType} message=${error.toString()}',
          );
        }
        rethrow;
      }
      await _cache.write(key, encodedDocuments);
      if (kDebugMode) {
        debugPrint('[content-catalog] persistent cache write complete');
      }

      final items = documents
          .map((doc) => CourseSummary.fromDocument(doc.id, doc.data))
          .toList();
      if (kDebugMode) {
        debugPrint('[content-catalog] parsed courses=${items.length}');
      }

      _assertSameVersion(items.map((item) => item.contentVersion), active);
      _assertCatalogSize(items.length);
      if (kDebugMode) {
        debugPrint('[content-catalog] validation complete');
      }

      final frozen = List<CourseSummary>.unmodifiable(items);
      _catalogCache[active.contentVersion] = frozen;

      return VersionedContent(
        contentVersion: active.contentVersion,
        formatVersion: active.formatVersion,
        items: frozen,
      );
    } on ContentSourceException catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[content-catalog] source failure code=${error.code} '
          'message=${error.message}',
        );
      }
      if (!_isOffline(error.code)) {
        throw _mapSourceError(error, onContentPath: false);
      }

      final cached = await _readCachedCourses(key, active);

      if (cached == null) {
        throw _mapSourceError(error, onContentPath: false);
      }

      return VersionedContent(
        contentVersion: active.contentVersion,
        formatVersion: active.formatVersion,
        items: cached,
        fromCache: true,
      );
    }
  }

  /// Reads the lesson list of one course. Denied reads mean "locked".
  Future<VersionedContent<LessonSummary>> fetchLessons(String courseId) async {
    final active = await _activeVersion();
    final cacheKey = '${active.contentVersion}/$courseId';
    final memory = _lessonListCache[cacheKey];

    if (memory != null) {
      return VersionedContent(
        contentVersion: active.contentVersion,
        formatVersion: active.formatVersion,
        items: memory,
      );
    }

    final key = _lessonListKey(active.contentVersion, courseId);

    try {
      final documents = await _source.readLessons(
        active.contentVersion,
        courseId,
      );

      await _cache.write(key, _encodeDocuments(documents));

      final items = documents
          .map((doc) => LessonSummary.fromDocument(doc.id, doc.data))
          .toList();

      _assertSameVersion(items.map((item) => item.contentVersion), active);

      final frozen = List<LessonSummary>.unmodifiable(items);
      _lessonListCache[cacheKey] = frozen;

      return VersionedContent(
        contentVersion: active.contentVersion,
        formatVersion: active.formatVersion,
        items: frozen,
      );
    } on ContentSourceException catch (error) {
      // A locked course must stay locked, even if an older copy exists.
      if (!_isOffline(error.code)) {
        throw _mapSourceError(error, onContentPath: false);
      }

      final cached = await _readCachedLessons(key, active);

      if (cached == null) {
        throw _mapSourceError(error, onContentPath: false);
      }

      return VersionedContent(
        contentVersion: active.contentVersion,
        formatVersion: active.formatVersion,
        items: cached,
        fromCache: true,
      );
    }
  }

  /// Reads one lesson, including its ordered sections.
  Future<LessonContent> fetchLesson(String courseId, String lessonId) async {
    final active = await _activeVersion();
    final cacheKey = '${active.contentVersion}/$courseId/$lessonId';
    final memory = _lessonCache[cacheKey];

    if (memory != null) {
      return memory;
    }

    final key = _lessonKey(active.contentVersion, courseId, lessonId);

    try {
      final document = await _source.readLesson(
        active.contentVersion,
        courseId,
        lessonId,
      );

      if (document == null) {
        throw const ContentFailure(
          ContentFailure.unavailable,
          'The lesson is not part of the active content version.',
        );
      }

      await _cache.write(key, _encodeDocument(document));
      await _cacheLessonAssets(active, document.data);
      final renderDocument = await _localizeDocumentAssets(
        active.contentVersion,
        document,
      );

      final lesson = LessonContent.fromDocument(
        renderDocument.id,
        renderDocument.data,
        imageUrlResolver: LocalAssetConfig.resolve,
      );

      _assertSameVersion([lesson.contentVersion], active);

      _lessonCache[cacheKey] = lesson;
      return lesson;
    } on ContentSourceException catch (error) {
      if (!_isOffline(error.code)) {
        throw _mapSourceError(error, onContentPath: false);
      }

      final cached = await _readCachedLesson(key, active);

      if (cached == null) {
        throw _mapSourceError(error, onContentPath: false);
      }

      return cached;
    }
  }

  /// `course-01` is free. Everything else needs an own progress document whose
  /// status is not `locked`; a denial or a missing document means locked.
  ///
  /// The last positive decision is cached per account so a previously opened
  /// course stays readable offline. Only `course-01` can be opened by guests.
  Future<bool> isCourseUnlocked(String courseId) async {
    if (courseId == 'course-01') {
      return true;
    }

    final uid = _currentUid;

    if (uid == null) {
      return false;
    }

    final key = _unlockKey(uid, courseId);

    try {
      final data = await _source.readCourseProgress(uid, courseId);

      if (data == null) {
        await _cache.write(key, 'false');
        return false;
      }

      final unlocked = data['status'] != 'locked';
      await _cache.write(key, unlocked ? 'true' : 'false');
      return unlocked;
    } on ContentSourceException catch (error) {
      if (_isOffline(error.code)) {
        return await _cache.read(key) == 'true';
      }

      // Any other failure keeps the course closed; rules remain authoritative.
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Drops every in-memory projection; call after a version change or sign-out.
  void invalidateCache() {
    _catalogCache.clear();
    _lessonListCache.clear();
    _lessonCache.clear();
  }

  /// Resolves the published version online, or the cached pointer offline.
  Future<_ActiveVersion> _activeVersion() async {
    try {
      return await _resolveVersion();
    } on ContentFailure catch (error) {
      if (!error.isOffline) {
        rethrow;
      }

      final cached = await _cache.readPointer();

      if (cached == null || cached.formatVersion != _supportedFormatVersion) {
        rethrow;
      }

      return _ActiveVersion(
        contentVersion: cached.contentVersion,
        formatVersion: cached.formatVersion,
        assets: const [],
      );
    }
  }

  Future<_ActiveVersion> _resolveVersion() async {
    if (offlineOverride) {
      throw const ContentFailure(
        ContentFailure.offline,
        'You are offline. Showing the last downloaded content.',
      );
    }

    Map<String, dynamic>? pointerData;

    try {
      pointerData = await _source.readPointer();
    } on ContentSourceException catch (error) {
      throw _mapSourceError(error, onContentPath: true);
    }

    final contentVersion = pointerData?['contentVersion'];
    final formatVersion = pointerData?['formatVersion'];

    if (contentVersion is! String || contentVersion.isEmpty) {
      throw const ContentFailure(
        ContentFailure.unavailable,
        'No content version is published.',
      );
    }

    if (formatVersion != _supportedFormatVersion) {
      throw const ContentFailure(
        ContentFailure.unavailable,
        'This app does not understand the published content format.',
      );
    }

    Map<String, dynamic>? versionDoc;
    try {
      versionDoc = await _source.readVersion(contentVersion);

      if (versionDoc == null || versionDoc['status'] != 'published') {
        throw const ContentFailure(
          ContentFailure.unavailable,
          'The published content version is not active.',
        );
      }
    } on ContentSourceException catch (error) {
      throw _mapSourceError(error, onContentPath: true);
    }

    await _cache.writePointer(
      CachedContentPointer(
        contentVersion: contentVersion,
        formatVersion: _supportedFormatVersion,
      ),
    );
    await _cache.pruneVersions(contentVersion);

    return _ActiveVersion(
      contentVersion: contentVersion,
      formatVersion: _supportedFormatVersion,
      assets: (versionDoc['assets'] is List)
          ? (versionDoc['assets'] as List)
                .whereType<Map>()
                .map((asset) => Map<String, dynamic>.from(asset))
                .toList(growable: false)
          : const [],
    );
  }

  String? get _currentUid {
    try {
      if (Firebase.apps.isEmpty) {
        return auth?.currentUser?.uid;
      }

      return (auth ?? FirebaseAuth.instance).currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  Future<List<CourseSummary>?> _readCachedCourses(
    String key,
    _ActiveVersion active,
  ) async {
    final documents = await _readCachedDocuments(key);

    if (documents == null) {
      return null;
    }

    final items = documents
        .map((doc) => CourseSummary.fromDocument(doc.id, doc.data))
        .toList();

    if (items.any((item) => item.contentVersion != active.contentVersion)) {
      return null;
    }

    try {
      _assertCatalogSize(items.length);
    } on ContentFailure {
      return null;
    }

    final frozen = List<CourseSummary>.unmodifiable(items);
    _catalogCache[active.contentVersion] = frozen;
    return frozen;
  }

  Future<List<LessonSummary>?> _readCachedLessons(
    String key,
    _ActiveVersion active,
  ) async {
    final documents = await _readCachedDocuments(key);

    if (documents == null) {
      return null;
    }

    final items = documents
        .map((doc) => LessonSummary.fromDocument(doc.id, doc.data))
        .toList();

    if (items.any((item) => item.contentVersion != active.contentVersion)) {
      return null;
    }

    return List<LessonSummary>.unmodifiable(items);
  }

  Future<LessonContent?> _readCachedLesson(
    String key,
    _ActiveVersion active,
  ) async {
    final raw = await _cache.read(key);

    if (raw == null) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);

      if (decoded is! Map) {
        return null;
      }

      final document = _decodeDocument(Map<String, dynamic>.from(decoded));

      if (document == null) {
        return null;
      }

      final renderDocument = await _localizeDocumentAssets(
        active.contentVersion,
        document,
      );
      final lesson = LessonContent.fromDocument(
        renderDocument.id,
        renderDocument.data,
        imageUrlResolver: LocalAssetConfig.resolve,
      );

      if (lesson.contentVersion != active.contentVersion) {
        return null;
      }

      return LessonContent.fromDocument(
        renderDocument.id,
        renderDocument.data,
        fromCache: true,
        imageUrlResolver: LocalAssetConfig.resolve,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _cacheLessonAssets(
    _ActiveVersion active,
    Map<String, dynamic> data,
  ) async {
    final assetStore = _cache is ContentAssetStore
        ? _cache as ContentAssetStore
        : null;
    if (assetStore == null || data['sections'] is! List) return;
    for (final raw in (data['sections'] as List).whereType<Map>()) {
      final storedUrl = raw['imageUrl'];
      if (storedUrl is! String) continue;
      final manifest = active.assets.where((asset) {
        final imageUrl = asset['imageUrl'];
        return imageUrl is String &&
            Uri.tryParse(imageUrl)?.path == Uri.tryParse(storedUrl)?.path;
      }).firstOrNull;
      final sha = manifest?['sha256'];
      final bytes = manifest?['bytes'];
      if (manifest == null || sha is! String || bytes is! int) continue;
      await assetStore.cacheRemoteAsset(
        contentVersion: active.contentVersion,
        sourceUrl: LocalAssetConfig.resolve(storedUrl),
        expectedSha256: sha,
        expectedBytes: bytes,
      );
    }
  }

  Future<ContentDocument> _localizeDocumentAssets(
    String contentVersion,
    ContentDocument document,
  ) async {
    final assetStore = _cache is ContentAssetStore
        ? _cache as ContentAssetStore
        : null;
    final rawSections = document.data['sections'];
    if (assetStore == null || rawSections is! List) return document;
    final sections = <Map<String, dynamic>>[];
    for (final raw in rawSections.whereType<Map>()) {
      final section = Map<String, dynamic>.from(raw);
      final storedUrl = section['imageUrl'];
      if (storedUrl is String) {
        final local = await assetStore.cachedAssetUrl(
          contentVersion: contentVersion,
          sourceUrl: LocalAssetConfig.resolve(storedUrl),
        );
        if (local != null) section['imageUrl'] = local;
      }
      sections.add(section);
    }
    return ContentDocument(
      id: document.id,
      data: {...document.data, 'sections': sections},
    );
  }

  Future<List<ContentDocument>?> _readCachedDocuments(String key) async {
    final raw = await _cache.read(key);

    if (raw == null) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);

      if (decoded is! List) {
        return null;
      }

      final documents = <ContentDocument>[];

      for (final entry in decoded) {
        if (entry is! Map) {
          return null;
        }

        final document = _decodeDocument(Map<String, dynamic>.from(entry));

        if (document == null) {
          return null;
        }

        documents.add(document);
      }

      return documents;
    } catch (_) {
      return null;
    }
  }

  String _encodeDocuments(List<ContentDocument> documents) {
    return jsonEncode(
      documents
          .map((doc) => {'id': doc.id, 'data': doc.data})
          .toList(growable: false),
      toEncodable: _encodeFirestoreValue,
    );
  }

  String _encodeDocument(ContentDocument document) {
    return jsonEncode({
      'id': document.id,
      'data': document.data,
    }, toEncodable: _encodeFirestoreValue);
  }

  ContentDocument? _decodeDocument(Map<String, dynamic> entry) {
    final id = entry['id'];
    final data = entry['data'];

    if (id is! String || data is! Map) {
      return null;
    }

    return ContentDocument(
      id: id,
      data: Map<String, dynamic>.from(_decodeFirestoreValue(data) as Map),
    );
  }

  Object? _encodeFirestoreValue(Object? value) {
    if (value is Timestamp) {
      return {
        r'$firestoreType': 'timestamp',
        'seconds': value.seconds,
        'nanoseconds': value.nanoseconds,
      };
    }

    return value;
  }

  Object? _decodeFirestoreValue(Object? value) {
    if (value is List) {
      return value.map(_decodeFirestoreValue).toList(growable: false);
    }

    if (value is Map) {
      if (value[r'$firestoreType'] == 'timestamp' &&
          value['seconds'] is int &&
          value['nanoseconds'] is int) {
        return Timestamp(value['seconds'] as int, value['nanoseconds'] as int);
      }

      return value.map(
        (key, item) => MapEntry(key, _decodeFirestoreValue(item)),
      );
    }

    return value;
  }

  String _catalogKey(String version) => '$version.catalog';

  String _lessonListKey(String version, String courseId) =>
      '$version.lessons.$courseId';

  String _lessonKey(String version, String courseId, String lessonId) =>
      '$version.lesson.$courseId.$lessonId';

  String _unlockKey(String uid, String courseId) => 'unlock.$uid.$courseId';

  ContentFailure _mapSourceError(
    ContentSourceException error, {
    required bool onContentPath,
  }) {
    switch (error.code) {
      case 'permission-denied':
        return onContentPath
            ? const ContentFailure(
                ContentFailure.unavailable,
                'Content is not available right now.',
              )
            : const ContentFailure(
                ContentFailure.locked,
                'This course is locked. Finish the previous course first.',
              );
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return const ContentFailure(
          ContentFailure.offline,
          'You are offline. Showing the last downloaded content.',
        );
      default:
        return ContentFailure(ContentFailure.unavailable, error.message);
    }
  }

  bool _isOffline(String code) {
    return code == 'unavailable' ||
        code == 'deadline-exceeded' ||
        code == 'network-request-failed';
  }

  void _assertSameVersion(Iterable<String> versions, _ActiveVersion active) {
    final stale = versions.any((version) => version != active.contentVersion);

    if (stale) {
      invalidateCache();

      throw const ContentFailure(
        ContentFailure.unavailable,
        'The content was updated. Please reload.',
      );
    }
  }

  void _assertCatalogSize(int count) {
    if (count > _maxCourses) {
      throw const ContentFailure(
        ContentFailure.unavailable,
        'The catalog is larger than this app version supports.',
      );
    }
  }
}

class _ActiveVersion {
  const _ActiveVersion({
    required this.contentVersion,
    required this.formatVersion,
    this.assets = const [],
  });

  final String contentVersion;
  final int formatVersion;
  final List<Map<String, dynamic>> assets;
}
