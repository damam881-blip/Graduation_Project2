import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/content/data/content_cache.dart';
import 'package:networking_fundamentals/features/content/data/content_repository.dart';
import 'package:networking_fundamentals/features/content/data/content_source.dart';

import 'support/content_fakes.dart';

void main() {
  test(
    'catalog with Firestore timestamps caches and reloads offline',
    () async {
      final source = FakeContentSource();
      final cache = MemoryContentCacheStore();

      source.courseDocs = List.generate(
        6,
        (index) => ContentDocument(
          id: 'course-0${index + 1}',
          data: {
            ...courseData(
              order: index + 1,
              titleEn: 'Course ${index + 1}',
              titleAr: 'الدورة ${index + 1}',
            ),
            'createdAt': Timestamp(1797353633, 820000000),
            'updatedAt': Timestamp(1797353634, 120000000),
          },
        ),
      );

      final online = ContentRepository(source: source, cache: cache);
      final fetched = await online.fetchCatalog();

      expect(fetched.items, hasLength(6));
      expect(fetched.fromCache, isFalse);

      final serialized = cache.values['v004.catalog'];
      expect(serialized, isNotNull);
      expect(serialized, contains(r'"$firestoreType":"timestamp"'));

      source.online = false;
      final offline = ContentRepository(source: source, cache: cache);
      final restored = await offline.fetchCatalog();

      expect(restored.items, hasLength(6));
      expect(restored.items.first.courseId, 'course-01');
      expect(restored.fromCache, isTrue);
    },
  );
}
