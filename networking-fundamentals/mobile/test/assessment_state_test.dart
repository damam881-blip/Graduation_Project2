import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/auth/courses/ai_tutor_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/assessment_unavailable_screen.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

/// The graded quiz flow is a later phase. These tests pin the honest state so
/// no simulated quiz can quietly reappear and be mistaken for grading.
void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('assessment screen states that grading is not available', (
    tester,
  ) async {
    await pump(
      tester,
      const AssessmentUnavailableScreen(courseTitle: 'Course'),
    );

    expect(
      find.text("Graded checkpoints aren't available yet"),
      findsOneWidget,
    );
    expect(
      find.textContaining('cannot grade checkpoint answers'),
      findsOneWidget,
    );
    expect(find.text('What still works'), findsOneWidget);

    // No quiz controls are offered.
    expect(find.byType(Radio<String>), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('Submit answer'), findsNothing);
  });

  testWidgets('assessment screen returns to the lesson', (tester) async {
    await pump(
      tester,
      const AssessmentUnavailableScreen(courseTitle: 'Course'),
    );

    await tester.tap(find.text('Back to lesson'));
    await tester.pumpAndSettle();

    expect(find.byType(AssessmentUnavailableScreen), findsNothing);
  });

  testWidgets('AI tutor shows the grounded chat entry state', (tester) async {
    await pump(
      tester,
      const AiTutorScreen(
        initialIsCourseContext: true,
        lessonTitle: 'Network topologies',
      ),
    );

    expect(find.text('Ask your first question'), findsOneWidget);
    expect(
      find.textContaining('Answers come only from approved lessons'),
      findsOneWidget,
    );
    expect(find.text('Network topologies'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
