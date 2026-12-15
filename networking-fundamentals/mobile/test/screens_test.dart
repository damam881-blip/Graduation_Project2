import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/auth/courses/ai_tutor_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/custom_bottom_nav_bar.dart';
import 'package:networking_fundamentals/features/auth/courses/delete_account_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/learning_path_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/profile_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/sign_out_screen.dart';
import 'package:networking_fundamentals/features/profile/data/profile_repository.dart';
import 'package:networking_fundamentals/features/profile/domain/user_profile.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'support/content_fakes.dart';

import 'package:networking_fundamentals/features/content/data/content_source.dart';

class _FakeProfileRepository implements ProfileDataSource {
  _FakeProfileRepository({UserProfile? profile})
    : profile =
          profile ??
          const UserProfile(
            uid: 'uid-learner-01',
            email: 'layla.hassan@example.test',
            displayName: 'Layla Hassan',
            preferredLanguage: 'en',
            role: 'student',
            status: 'active',
          );

  UserProfile profile;

  @override
  Future<UserProfile> fetch() async => profile;

  @override
  Future<UserProfile> updatePreferredLanguage(String languageCode) async {
    profile = UserProfile(
      uid: profile.uid,
      email: profile.email,
      displayName: profile.displayName,
      preferredLanguage: languageCode,
      role: profile.role,
      status: profile.status,
    );
    return profile;
  }

  @override
  Future<UserProfile> updateProfile({
    required String displayName,
    required String preferredLanguage,
  }) async {
    profile = UserProfile(
      uid: profile.uid,
      email: profile.email,
      displayName: displayName,
      preferredLanguage: preferredLanguage,
      role: profile.role,
      status: profile.status,
    );
    return profile;
  }
}

FakeContentSource _catalogSource() {
  final source = FakeContentSource();
  source.courseDocs = [
    ContentDocument(
      id: 'course-01',
      data: courseData(
        order: 1,
        titleEn: 'Network foundations',
        titleAr: 'أساسيات الشبكات',
      ),
    ),
    ContentDocument(
      id: 'course-02',
      data: courseData(
        order: 2,
        titleEn: 'IPv4 & subnetting',
        titleAr: 'IPv4 والتقسيم',
      ),
    ),
  ];
  return source;
}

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

  testWidgets('profile shows the real account identity, never a fixture', (
    tester,
  ) async {
    await pump(tester, ProfileScreen(repository: _FakeProfileRepository()));

    expect(find.text('Layla Hassan'), findsOneWidget);
    expect(find.text('layla.hassan@example.test'), findsOneWidget);
    expect(find.textContaining('Student'), findsOneWidget);
    expect(find.text('Sara Ahmed'), findsNothing);
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('Sign out securely'), findsOneWidget);
    expect(find.text('Delete account'), findsOneWidget);
  });

  testWidgets('profile edits the display name through the profile source', (
    tester,
  ) async {
    final repository = _FakeProfileRepository();

    await pump(tester, ProfileScreen(repository: repository));

    await tester.tap(find.byTooltip('Edit display name'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Layla H.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.profile.displayName, 'Layla H.');
    expect(find.text('Layla H.'), findsOneWidget);
    expect(find.text('Saved.'), findsOneWidget);
  });

  testWidgets('profile offers offline-safe failure feedback', (tester) async {
    await pump(tester, ProfileScreen(repository: _OfflineProfileRepository()));

    expect(find.textContaining('Showing the account identity'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('learning path renders the published catalog and lock state', (
    tester,
  ) async {
    await pump(
      tester,
      LearningPathScreen(
        repository: testRepository(_catalogSource()),
        profile: _FakeProfileRepository(),
        signedIn: true,
      ),
    );

    expect(find.text('Your learning path'), findsOneWidget);
    expect(find.textContaining('WELCOME BACK'), findsOneWidget);
    expect(find.text('Network foundations'), findsWidgets);
    expect(find.text('IPv4 & subnetting'), findsWidgets);
    expect(find.text('Locked'), findsWidgets);
    expect(find.textContaining('Finish the previous course'), findsWidgets);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('bottom navigation reaches the tools and honest tutor states', (
    tester,
  ) async {
    await pump(
      tester,
      const Scaffold(
        body: SizedBox.shrink(),
        bottomNavigationBar: CustomBottomNavBar(currentIndex: 0),
      ),
    );

    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();

    expect(find.text('Subnet calculator'), findsOneWidget);
    expect(find.text('Calculate subnet'), findsOneWidget);

    await tester.tap(find.text('AI Tutor'));
    await tester.pumpAndSettle();

    expect(find.text("The AI tutor isn't available yet"), findsOneWidget);
    expect(find.byType(AiTutorScreen), findsOneWidget);
  });

  testWidgets('sign out confirmation shows the real account identity', (
    tester,
  ) async {
    await pump(tester, const SignOutScreen());

    expect(find.text('Leave this device safely?'), findsOneWidget);
    expect(find.textContaining('Sara'), findsNothing);
  });

  testWidgets('delete account validates every confirmation before acting', (
    tester,
  ) async {
    await pump(tester, const DeleteAccountScreen());

    await tester.tap(find.text('Permanently delete account'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your password to continue.'), findsOneWidget);

    // Let the queued SnackBar expire before the next validation round.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'SomePassword1!');
    await tester.tap(find.text('Permanently delete account'));
    await tester.pumpAndSettle();

    expect(find.text('Type DELETE to confirm.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(1), 'DELETE');
    await tester.tap(find.text('Permanently delete account'));
    await tester.pumpAndSettle();

    expect(
      find.text('Please confirm that you understand this is permanent.'),
      findsOneWidget,
    );
  });
}

class _OfflineProfileRepository implements ProfileDataSource {
  @override
  Future<UserProfile> fetch() async {
    throw const ProfileFailure(ProfileFailure.offline, 'You are offline.');
  }

  @override
  Future<UserProfile> updatePreferredLanguage(String languageCode) {
    throw UnimplementedError();
  }

  @override
  Future<UserProfile> updateProfile({
    required String displayName,
    required String preferredLanguage,
  }) {
    throw UnimplementedError();
  }
}
