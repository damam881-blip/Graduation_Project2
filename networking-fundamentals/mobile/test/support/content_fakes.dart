import 'package:networking_fundamentals/features/content/data/content_cache.dart';
import 'package:networking_fundamentals/features/content/data/content_repository.dart';
import 'package:networking_fundamentals/features/content/data/content_source.dart';

/// The content version every test fixture claims to belong to.
const String kTestVersion = 'v004';

/// In-memory stand-in for Firestore content reads.
///
/// Toggling [online] simulates a transport failure with the same error code the
/// real SDK reports, which lets tests drive the repository's offline fallback
/// without a network or an emulator.
class FakeContentSource implements ContentSource {
  FakeContentSource({this.online = true});

  bool online;

  List<ContentDocument> courseDocs = [];
  final Map<String, List<ContentDocument>> lessonLists = {};
  final Map<String, ContentDocument> lessons = {};
  final Map<String, Map<String, dynamic>> progress = {};

  void _failIfOffline() {
    if (!online) {
      throw const ContentSourceException('unavailable', 'simulated offline');
    }
  }

  @override
  Future<Map<String, dynamic>?> readPointer() async {
    _failIfOffline();
    return {'contentVersion': kTestVersion, 'formatVersion': 1};
  }

  @override
  Future<Map<String, dynamic>?> readVersion(String contentVersion) async {
    _failIfOffline();
    return {'contentVersion': contentVersion, 'status': 'published'};
  }

  @override
  Future<List<ContentDocument>> readCourses(String contentVersion) async {
    _failIfOffline();
    return courseDocs;
  }

  @override
  Future<List<ContentDocument>> readLessons(
    String contentVersion,
    String courseId,
  ) async {
    _failIfOffline();
    return lessonLists[courseId] ?? const [];
  }

  @override
  Future<ContentDocument?> readLesson(
    String contentVersion,
    String courseId,
    String lessonId,
  ) async {
    _failIfOffline();
    return lessons['$courseId/$lessonId'];
  }

  @override
  Future<Map<String, dynamic>?> readCourseProgress(
    String uid,
    String courseId,
  ) async {
    _failIfOffline();
    return progress['$uid/$courseId'];
  }
}

/// Repository wired to fakes so widget tests never touch Firebase.
ContentRepository testRepository(
  FakeContentSource source, {
  ContentCacheStore? cache,
}) {
  return ContentRepository(
    source: source,
    cache: cache ?? MemoryContentCacheStore(),
  );
}

Map<String, dynamic> courseData({
  required int order,
  required String titleEn,
  required String titleAr,
  String descriptionEn = 'Description',
  String descriptionAr = 'الوصف',
  int lessonCount = 2,
  int estimatedMinutes = 30,
  String? finalQuizId,
}) {
  return {
    'courseId': 'course-0$order',
    'order': order,
    'title': {'en': titleEn, 'ar': titleAr},
    'description': {'en': descriptionEn, 'ar': descriptionAr},
    'estimatedMinutes': estimatedMinutes,
    'lessonCount': lessonCount,
    'finalQuizId': finalQuizId,
    'contentVersion': kTestVersion,
  };
}

Map<String, dynamic> lessonSummaryData({
  required int order,
  required String titleEn,
  required String titleAr,
  int estimatedMinutes = 15,
  String? quizId,
}) {
  return {
    'lessonId': 'lesson-01-0$order',
    'order': order,
    'title': {'en': titleEn, 'ar': titleAr},
    'summary': {'en': 'Summary', 'ar': 'الملخص'},
    'estimatedMinutes': estimatedMinutes,
    'contentVersion': kTestVersion,
    'quizId': quizId,
  };
}

Map<String, dynamic> lessonContentData({
  required int order,
  required String titleEn,
  required String titleAr,
  required List<Map<String, dynamic>> sections,
  Map<String, dynamic>? checkpoint,
  String? quizId,
}) {
  return {
    'lessonId': 'lesson-01-0$order',
    'courseId': 'course-01',
    'order': order,
    'title': {'en': titleEn, 'ar': titleAr},
    'summary': {'en': 'Summary', 'ar': 'الملخص'},
    'estimatedMinutes': 15,
    'sections': sections,
    'checkpoint': checkpoint,
    'contentVersion': kTestVersion,
    'quizId': quizId,
  };
}
