import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/auth/courses/course_detail_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/courses_catalog_screen.dart';
import 'package:networking_fundamentals/features/auth/register_screen.dart';
import 'package:networking_fundamentals/features/content/data/content_source.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'support/content_fakes.dart';

FakeContentSource _source() {
  final source = FakeContentSource();

  source.courseDocs = [
    ContentDocument(
      id: 'course-01',
      data: courseData(
        order: 1,
        titleEn: 'Open Course',
        titleAr: 'دورة مفتوحة',
        descriptionEn: 'Free course',
        descriptionAr: 'دورة مجانية',
      ),
    ),
    ContentDocument(
      id: 'course-02',
      data: courseData(
        order: 2,
        titleEn: 'Locked Course',
        titleAr: 'دورة مقفلة',
        descriptionEn: 'Requires access',
        descriptionAr: 'تتطلب الوصول',
      ),
    ),
  ];

  source.lessonLists['course-01'] = [
    ContentDocument(
      id: 'lesson-01-01',
      data: lessonSummaryData(
        order: 1,
        titleEn: 'First lesson',
        titleAr: 'الدرس الأول',
      ),
    ),
  ];

  return source;
}

void main() {
  Future<void> pumpCatalog(
    WidgetTester tester, {
    required bool signedIn,
  }) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: CoursesCatalogScreen(
          repository: testRepository(_source()),
          signedIn: signedIn,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('catalog lists published courses without invented progress', (
    tester,
  ) async {
    await pumpCatalog(tester, signedIn: false);

    expect(find.text('Open Course'), findsOneWidget);
    expect(find.text('Locked Course'), findsOneWidget);
    expect(find.text('Open'), findsWidgets);
    expect(find.text('Locked'), findsWidgets);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets(
    'guest tap on locked course explains restriction and opens signup',
    (tester) async {
      await pumpCatalog(tester, signedIn: false);

      await tester.tap(find.byKey(const ValueKey('course-card-course-02')));
      await tester.pumpAndSettle();

      expect(find.text('Access Restricted'), findsOneWidget);
      expect(find.text('Create an account to unlock'), findsWidgets);
      expect(find.byType(CourseDetailScreen), findsNothing);

      await tester.tap(find.text('Create a free account').last);
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.byType(CourseDetailScreen), findsNothing);
    },
  );

  testWidgets('signed-in locked course explains prerequisite without opening', (
    tester,
  ) async {
    await pumpCatalog(tester, signedIn: true);

    await tester.tap(find.byKey(const ValueKey('course-card-course-02')));
    await tester.pumpAndSettle();

    expect(find.text('Access Restricted'), findsOneWidget);
    expect(find.text('Finish the previous course to unlock'), findsWidgets);
    expect(find.byType(CourseDetailScreen), findsNothing);
    expect(find.byType(RegisterScreen), findsNothing);
  });

  testWidgets('open course tap navigates to course detail', (tester) async {
    await pumpCatalog(tester, signedIn: false);

    await tester.tap(find.byKey(const ValueKey('course-card-course-01')));
    await tester.pumpAndSettle();

    expect(find.byType(CourseDetailScreen), findsOneWidget);
    expect(find.textContaining('First lesson'), findsOneWidget);
  });
}
