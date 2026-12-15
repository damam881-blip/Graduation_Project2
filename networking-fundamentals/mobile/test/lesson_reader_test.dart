import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/auth/courses/lesson_reader_screen.dart';
import 'package:networking_fundamentals/features/content/data/content_cache.dart';
import 'package:networking_fundamentals/features/content/data/content_source.dart';
import 'package:networking_fundamentals/features/content/domain/content_models.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'support/content_fakes.dart';

const course = CourseSummary(
  courseId: 'course-01',
  order: 1,
  title: LocalizedText(en: 'Network foundations', ar: 'أساسيات الشبكات'),
  description: LocalizedText(en: 'Start here', ar: 'ابدأ هنا'),
  estimatedMinutes: 60,
  lessonCount: 2,
  finalQuizId: null,
  contentVersion: kTestVersion,
);

const lessonSummary = LessonSummary(
  lessonId: 'lesson-01-02',
  order: 2,
  title: LocalizedText(en: 'Network Topologies', ar: 'طوبولوجيا الشبكات'),
  summary: LocalizedText(en: 'Topologies', ar: 'الطوبولوجيا'),
  estimatedMinutes: 15,
  contentVersion: kTestVersion,
);

Map<String, dynamic> _lessonData() {
  return lessonContentData(
    order: 2,
    titleEn: 'Network Topologies',
    titleAr: 'طوبولوجيا الشبكات',
    sections: [
      {
        'sectionId': 'sec-01',
        'order': 1,
        'type': 'text',
        'text': {'en': '**Intro** *text* with `code`', 'ar': 'نص المقدمة'},
      },
      {
        'sectionId': 'sec-02',
        'order': 2,
        'type': 'example',
        'text': {'en': 'Example text', 'ar': 'نص المثال'},
      },
      {
        'sectionId': 'sec-03',
        'order': 3,
        'type': 'video',
        'text': {'en': '', 'ar': ''},
        'provider': 'youtube',
        'videoId': '00000000000',
        'fallback': {'en': 'Video fallback shown', 'ar': 'نص بديل للفيديو'},
      },
      {
        'sectionId': 'sec-04',
        'order': 4,
        'type': 'image',
        'text': {'en': '', 'ar': ''},
        'imageUrl': 'http://127.0.0.1:1/network-diagram.svg',
        'alt': {'en': 'Network diagram', 'ar': 'Network diagram'},
      },
    ],
  );
}

FakeContentSource _source({bool online = true}) {
  final source = FakeContentSource(online: online);
  source.lessons['course-01/lesson-01-02'] = ContentDocument(
    id: 'lesson-01-02',
    data: _lessonData(),
  );
  return source;
}

Future<void> _pumpReader(
  WidgetTester tester,
  FakeContentSource source, {
  ContentCacheStore? cache,
}) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [AppLocalizations.delegate],
      home: LessonReaderScreen(
        course: course,
        lesson: lessonSummary,
        repository: testRepository(source, cache: cache),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lesson reader renders examples, SVGs and video fallback', (
    tester,
  ) async {
    await _pumpReader(tester, _source());

    expect(find.byType(MarkdownBody), findsNWidgets(2));
    final renderedText = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((widget) => widget.text.toPlainText())
        .join(' ');
    expect(renderedText, contains('Intro'));
    expect(renderedText, contains('text'));
    expect(renderedText, isNot(contains('**')));
    expect(find.text('Example text'), findsOneWidget);
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.text('Video fallback shown'), findsOneWidget);
  });

  testWidgets('offline copy of an opened lesson is readable and labelled', (
    tester,
  ) async {
    final source = _source();
    final cache = MemoryContentCacheStore();

    final online = testRepository(source, cache: cache);
    final cached = await online.fetchLesson('course-01', 'lesson-01-02');
    expect(cached.fromCache, isFalse);

    // Simulate a lost connection and a fresh repository. Sharing the store
    // models persistence across repository instances; a separate platform
    // integration test is still needed to exercise SharedPreferences itself.
    source.online = false;
    final offline = testRepository(source, cache: cache);
    final restored = await offline.fetchLesson('course-01', 'lesson-01-02');

    expect(restored.fromCache, isTrue);
    expect(restored.sections.length, 4);

    await _pumpReader(tester, source, cache: cache);

    expect(find.textContaining('Offline copy'), findsOneWidget);
    expect(find.text('Example text'), findsOneWidget);
  });

  testWidgets('a lesson outside the active version fails honestly', (
    tester,
  ) async {
    final source = FakeContentSource();
    await _pumpReader(tester, source);

    expect(find.text('This lesson could not be loaded.'), findsOneWidget);
  });
}
