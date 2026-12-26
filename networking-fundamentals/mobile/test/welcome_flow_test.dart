import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';
import 'package:networking_fundamentals/features/auth/login_screen.dart';
import 'package:networking_fundamentals/features/auth/register_screen.dart';
import 'package:networking_fundamentals/main.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('welcome screen toggles theme and language', (tester) async {
    await pumpApp(tester);

    final state = tester.state<MyAppState>(find.byType(MyApp));
    expect(state.isDarkMode, isTrue);

    await tester.tap(find.byIcon(Icons.brightness_6));
    await tester.pumpAndSettle();

    expect(state.isDarkMode, isFalse);

    await tester.tap(find.text('عربي'));
    await tester.pumpAndSettle();

    expect(find.text('English'), findsOneWidget);
  });

  testWidgets('welcome screen opens sign in and registration', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Sign in to continue'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Continue as guest'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create a free account'));
    await tester.pumpAndSettle();

    expect(find.text('Start your learning path'), findsOneWidget);
    expect(find.text('Create my account'), findsOneWidget);
  });

  testWidgets(
    'registration validates the required fields before calling Auth',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          home: RegisterScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create my account'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter your full name.'), findsOneWidget);
      expect(find.text('Please enter your email.'), findsOneWidget);
      expect(find.text('Please enter a password.'), findsOneWidget);
      expect(find.text('Please confirm your password.'), findsOneWidget);
    },
  );

  testWidgets('registration rejects a mismatched confirmation password', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [AppLocalizations.delegate],
        home: RegisterScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Test Learner');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'learner@example.test',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'Password1!');
    await tester.enterText(find.byType(TextFormField).at(3), 'Password2!');
    await tester.tap(find.text('Create my account'));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match.'), findsOneWidget);
  });

  testWidgets('login validates the required fields before calling Auth', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [AppLocalizations.delegate],
        home: LoginScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in securely'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter your email.'), findsOneWidget);
    expect(find.text('Please enter your password.'), findsOneWidget);
  });

  group('welcome screen responsive layout', () {
    const widths = <double>[320, 360, 375, 393, 412];

    for (final width in widths) {
      testWidgets('renders without overflow at ${width}dp (English)',
          (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(const ProviderScope(child: MyApp()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Sign in to continue'), findsOneWidget);
        expect(find.text('Create a free account'), findsOneWidget);
        expect(find.text('Explore as a guest'), findsOneWidget);
        expect(find.byIcon(Icons.hub_outlined), findsOneWidget);
        expect(find.byIcon(Icons.brightness_6), findsOneWidget);

        // Controls remain functional.
        await tester.tap(find.byIcon(Icons.brightness_6));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Language toggle is tappable (label depends on locale).
        final enToggle = find.text('English');
        final arToggle = find.text('عربي');
        expect(
          enToggle.evaluate().isNotEmpty || arToggle.evaluate().isNotEmpty,
          isTrue,
        );
      });

      testWidgets('renders without overflow at ${width}dp (Arabic)',
          (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(const ProviderScope(child: MyApp()));
        await tester.pumpAndSettle();

        // Switch to Arabic.
        await tester.tap(find.text('عربي'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('English'), findsOneWidget);
        // Core controls still visible/functional after locale switch.
        expect(find.byIcon(Icons.hub_outlined), findsOneWidget);
        expect(find.byIcon(Icons.brightness_6), findsOneWidget);

        await tester.tap(find.byIcon(Icons.brightness_6));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
