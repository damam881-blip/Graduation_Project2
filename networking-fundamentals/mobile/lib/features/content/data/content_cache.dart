import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// The active version recorded together with the offline content copy.
class CachedContentPointer {
  const CachedContentPointer({
    required this.contentVersion,
    required this.formatVersion,
  });

  final String contentVersion;
  final int formatVersion;

  Map<String, dynamic> toJson() => {
    'contentVersion': contentVersion,
    'formatVersion': formatVersion,
  };

  static CachedContentPointer? fromJson(Object? value) {
    if (value is! Map) {
      return null;
    }

    final version = value['contentVersion'];
    final format = value['formatVersion'];

    if (version is! String || version.isEmpty || format is! int) {
      return null;
    }

    return CachedContentPointer(contentVersion: version, formatVersion: format);
  }
}

/// Persistent storage for approved public content.
///
/// Only published lesson/catalog payloads are stored; profile, progress and
/// assessment state are never written here. That keeps the cache shareable
/// between accounts without exposing private data.
abstract class ContentCacheStore {
  Future<CachedContentPointer?> readPointer();

  Future<void> writePointer(CachedContentPointer pointer);

  Future<String?> read(String key);

  Future<void> write(String key, String value);

  /// Removes keys belonging to older content versions.
  Future<void> pruneVersions(String activeVersion);

  /// Removes only account-scoped access decisions; public content remains.
  Future<void> clearAccount(String uid);
}

/// Persistent SQLite metadata plus app-filesystem asset storage.
///
/// JSON lesson/catalog payloads live in SQLite rows. Images/SVGs are validated
/// before an atomic file rename and are referenced from the [assets] table;
/// binary bytes never live in SQLite.
class SqliteContentCacheStore implements ContentCacheStore, ContentAssetStore {
  SqliteContentCacheStore({http.Client? client})
    : _client = client ?? http.Client();

  static const String prefix = 'contentCache.';
  static const String pointerKey = '${prefix}pointer';

  final http.Client _client;
  Database? _database;
  Directory? _assetDirectory;

  Future<Database> get _db async {
    if (_database != null) return _database!;
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    _assetDirectory = Directory(path.join(directory.path, 'content-assets'));
    await _assetDirectory!.create(recursive: true);
    _database = await openDatabase(
      path.join(directory.path, 'content-cache.sqlite'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE cache_entries (
            cache_key TEXT PRIMARY KEY,
            value TEXT NOT NULL,
            content_version TEXT,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE assets (
            asset_key TEXT PRIMARY KEY,
            content_version TEXT NOT NULL,
            source_url TEXT NOT NULL,
            local_path TEXT NOT NULL,
            sha256 TEXT NOT NULL,
            bytes INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
    );
    return _database!;
  }

  @override
  Future<CachedContentPointer?> readPointer() async {
    try {
      final row = await (await _db).query(
        'cache_entries',
        where: 'cache_key = ?',
        whereArgs: [pointerKey],
        limit: 1,
      );
      final raw = row.isEmpty ? null : row.single['value'] as String;
      return raw == null
          ? null
          : CachedContentPointer.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writePointer(CachedContentPointer pointer) async {
    try {
      await write(pointerKey, jsonEncode(pointer.toJson()));
    } catch (_) {
      // Cache writes are best effort.
    }
  }

  @override
  Future<String?> read(String key) async {
    try {
      final row = await (await _db).query(
        'cache_entries',
        where: 'cache_key = ?',
        whereArgs: ['$prefix$key'],
        limit: 1,
      );
      return row.isEmpty ? null : row.single['value'] as String;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      final fullKey = key == pointerKey ? key : '$prefix$key';
      final version = _versionFromKey(fullKey);
      await (await _db).insert('cache_entries', {
        'cache_key': fullKey,
        'value': value,
        'content_version': version,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {
      // Cache writes are best effort.
    }
  }

  @override
  Future<void> pruneVersions(String activeVersion) async {
    try {
      final db = await _db;
      await db.delete(
        'cache_entries',
        where:
            'cache_key != ? AND cache_key NOT LIKE ? AND '
            '(content_version IS NULL OR content_version != ?)',
        whereArgs: [pointerKey, '${prefix}unlock.%', activeVersion],
      );
      await db.delete(
        'assets',
        where: 'content_version != ?',
        whereArgs: [activeVersion],
      );
    } catch (_) {
      // A failed prune leaves harmless stale entries behind.
    }
  }

  @override
  Future<void> clearAccount(String uid) async {
    try {
      await (await _db).delete(
        'cache_entries',
        where: 'cache_key LIKE ?',
        whereArgs: ['$prefix${'unlock.$uid'}%'],
      );
    } catch (_) {
      // Account cleanup is best effort; Auth sign-out must still complete.
    }
  }

  @override
  Future<String?> cacheRemoteAsset({
    required String contentVersion,
    required String sourceUrl,
    required String expectedSha256,
    required int expectedBytes,
  }) async {
    try {
      final response = await _client
          .get(Uri.parse(sourceUrl))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      final bytes = response.bodyBytes;
      if (bytes.length != expectedBytes ||
          sha256.convert(bytes).toString() != expectedSha256) {
        return null;
      }

      final db = await _db;
      final assetKey = _assetKey(contentVersion, sourceUrl);
      final directory = Directory(
        path.join(_assetDirectory!.path, contentVersion),
      );
      await directory.create(recursive: true);
      final finalFile = File(path.join(directory.path, expectedSha256));
      final tempFile = File(
        '${finalFile.path}.tmp-${DateTime.now().microsecondsSinceEpoch}',
      );
      await tempFile.writeAsBytes(bytes, flush: true);
      await tempFile.rename(finalFile.path);
      await db.insert('assets', {
        'asset_key': assetKey,
        'content_version': contentVersion,
        'source_url': sourceUrl,
        'local_path': finalFile.path,
        'sha256': expectedSha256,
        'bytes': bytes.length,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return finalFile.uri.toString();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> cachedAssetUrl({
    required String contentVersion,
    required String sourceUrl,
  }) async {
    try {
      final rows = await (await _db).query(
        'assets',
        where: 'asset_key = ?',
        whereArgs: [_assetKey(contentVersion, sourceUrl)],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final file = File(rows.single['local_path'] as String);
      return await file.exists() ? file.uri.toString() : null;
    } catch (_) {
      return null;
    }
  }

  String _assetKey(String version, String sourceUrl) => '$version|$sourceUrl';

  String? _versionFromKey(String key) {
    final relative = key.startsWith(prefix)
        ? key.substring(prefix.length)
        : key;
    final dot = relative.indexOf('.');
    return dot > 0 ? relative.substring(0, dot) : null;
  }
}

/// Asset operations are separate so memory-only test stores remain simple.
abstract class ContentAssetStore {
  Future<String?> cacheRemoteAsset({
    required String contentVersion,
    required String sourceUrl,
    required String expectedSha256,
    required int expectedBytes,
  });

  Future<String?> cachedAssetUrl({
    required String contentVersion,
    required String sourceUrl,
  });
}

/// Compatibility alias for callers that still name the old implementation.
typedef SharedPreferencesContentCacheStore = SqliteContentCacheStore;

/// In-memory store used by tests and as a safe fallback.
class MemoryContentCacheStore implements ContentCacheStore {
  final Map<String, String> _values = {};

  @override
  Future<CachedContentPointer?> readPointer() async {
    final raw = _values[SharedPreferencesContentCacheStore.pointerKey];
    return raw == null ? null : CachedContentPointer.fromJson(jsonDecode(raw));
  }

  @override
  Future<void> writePointer(CachedContentPointer pointer) async {
    _values[SharedPreferencesContentCacheStore.pointerKey] = jsonEncode(
      pointer.toJson(),
    );
  }

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> pruneVersions(String activeVersion) async {
    _values.removeWhere(
      (key, _) =>
          key != SharedPreferencesContentCacheStore.pointerKey &&
          !key.startsWith('unlock.') &&
          !key.startsWith('$activeVersion.'),
    );
  }

  @override
  Future<void> clearAccount(String uid) async {
    _values.removeWhere((key, _) => key.startsWith('unlock.$uid.'));
  }

  /// Visible only to tests that assert persisted bytes.
  Map<String, String> get values => Map.unmodifiable(_values);
}
