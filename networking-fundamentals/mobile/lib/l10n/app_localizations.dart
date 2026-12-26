import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @yourNetworkingLearningSpace.
  ///
  /// In en, this message translates to:
  /// **'YOUR NETWORKING LEARNING SPACE'**
  String get yourNetworkingLearningSpace;

  /// No description provided for @networkingFundamentals.
  ///
  /// In en, this message translates to:
  /// **'Networking Fundamentals'**
  String get networkingFundamentals;

  /// No description provided for @learnPracticeConnect.
  ///
  /// In en, this message translates to:
  /// **'LEARN · PRACTICE · CONNECT'**
  String get learnPracticeConnect;

  /// No description provided for @understandNetworkBuildFuture.
  ///
  /// In en, this message translates to:
  /// **'Understand the network.\nBuild your future.'**
  String get understandNetworkBuildFuture;

  /// No description provided for @sixConnectedCourses.
  ///
  /// In en, this message translates to:
  /// **'Six connected courses. Hands-on tools. A learning path you can keep.'**
  String get sixConnectedCourses;

  /// No description provided for @lanToWan.
  ///
  /// In en, this message translates to:
  /// **'LAN TO WAN'**
  String get lanToWan;

  /// No description provided for @laptop.
  ///
  /// In en, this message translates to:
  /// **'Laptop'**
  String get laptop;

  /// No description provided for @switchLabel.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchLabel;

  /// No description provided for @router.
  ///
  /// In en, this message translates to:
  /// **'Router'**
  String get router;

  /// No description provided for @ipRange.
  ///
  /// In en, this message translates to:
  /// **'192.168.10.0/24 → 192.168.20.0/24'**
  String get ipRange;

  /// No description provided for @routerForwardsPackets.
  ///
  /// In en, this message translates to:
  /// **'A router forwards packets between networks.'**
  String get routerForwardsPackets;

  /// No description provided for @signInToContinue.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue'**
  String get signInToContinue;

  /// No description provided for @createFreeAccount.
  ///
  /// In en, this message translates to:
  /// **'Create a free account'**
  String get createFreeAccount;

  /// No description provided for @exploreAsGuest.
  ///
  /// In en, this message translates to:
  /// **'Explore as a guest'**
  String get exploreAsGuest;

  /// No description provided for @termsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to our Terms and Privacy Policy.'**
  String get termsPrivacy;

  /// No description provided for @networkingFundamentalsUpper.
  ///
  /// In en, this message translates to:
  /// **'NETWORKING FUNDAMENTALS'**
  String get networkingFundamentalsUpper;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @pickUpWhereLeftOff.
  ///
  /// In en, this message translates to:
  /// **'Pick up where your learning left off.'**
  String get pickUpWhereLeftOff;

  /// No description provided for @signInTab.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTab;

  /// No description provided for @createAccountTab.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccountTab;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddress;

  /// No description provided for @emailHint.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get emailHint;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @signInSecurely.
  ///
  /// In en, this message translates to:
  /// **'Sign in securely'**
  String get signInSecurely;

  /// No description provided for @encryptedConnection.
  ///
  /// In en, this message translates to:
  /// **'Encrypted connection. Your password stays private.'**
  String get encryptedConnection;

  /// No description provided for @orKeepExploring.
  ///
  /// In en, this message translates to:
  /// **'OR KEEP EXPLORING'**
  String get orKeepExploring;

  /// No description provided for @continueAsGuest.
  ///
  /// In en, this message translates to:
  /// **'Continue as guest'**
  String get continueAsGuest;

  /// No description provided for @newToNetworking.
  ///
  /// In en, this message translates to:
  /// **'New to networking?'**
  String get newToNetworking;

  /// No description provided for @createAccountToSaveProgress.
  ///
  /// In en, this message translates to:
  /// **'Create an account to keep your profile in sync across devices.'**
  String get createAccountToSaveProgress;

  /// No description provided for @enterEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email.'**
  String get enterEmail;

  /// No description provided for @enterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email.'**
  String get enterValidEmail;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password.'**
  String get enterPassword;

  /// No description provided for @incorrectEmailOrPassword.
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get incorrectEmailOrPassword;

  /// No description provided for @validEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get validEmailRequired;

  /// No description provided for @accountDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get accountDisabled;

  /// No description provided for @tooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get tooManyAttempts;

  /// No description provided for @cannotConnectEmulator.
  ///
  /// In en, this message translates to:
  /// **'Cannot connect to the Firebase Emulator.'**
  String get cannotConnectEmulator;

  /// No description provided for @signInFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed.'**
  String get signInFailed;

  /// No description provided for @profileSyncWarning.
  ///
  /// In en, this message translates to:
  /// **'Signed in, but your profile was not synced. {message}'**
  String profileSyncWarning(String message);

  /// No description provided for @profileSyncStillFailing.
  ///
  /// In en, this message translates to:
  /// **'Profile sync still failing. {message}'**
  String profileSyncStillFailing(String message);

  /// No description provided for @unexpectedError.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error: {error}'**
  String unexpectedError(String error);

  /// No description provided for @unexpectedErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error.'**
  String get unexpectedErrorMessage;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved.'**
  String get saved;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. {message}'**
  String saveFailed(String message);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @learnerLabel.
  ///
  /// In en, this message translates to:
  /// **'Learner'**
  String get learnerLabel;

  /// No description provided for @noEmailAvailable.
  ///
  /// In en, this message translates to:
  /// **'No email on this account.'**
  String get noEmailAvailable;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @appearanceDark.
  ///
  /// In en, this message translates to:
  /// **'Dark · More immersive'**
  String get appearanceDark;

  /// No description provided for @appearanceLight.
  ///
  /// In en, this message translates to:
  /// **'Light · Brighter'**
  String get appearanceLight;

  /// No description provided for @roleStudent.
  ///
  /// In en, this message translates to:
  /// **'Student'**
  String get roleStudent;

  /// No description provided for @roleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get roleAdmin;

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// No description provided for @statusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get statusDisabled;

  /// No description provided for @statusDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get statusDeleted;

  /// No description provided for @signOutSession.
  ///
  /// In en, this message translates to:
  /// **'SIGN OUT SESSION'**
  String get signOutSession;

  /// No description provided for @signOutSecurely.
  ///
  /// In en, this message translates to:
  /// **'Sign out securely'**
  String get signOutSecurely;

  /// No description provided for @leaveDeviceSafely.
  ///
  /// In en, this message translates to:
  /// **'Leave this device safely?'**
  String get leaveDeviceSafely;

  /// No description provided for @signingOutAccount.
  ///
  /// In en, this message translates to:
  /// **'You\'re signing out of {name}\'s account.'**
  String signingOutAccount(String name);

  /// No description provided for @sessionTokenRemoved.
  ///
  /// In en, this message translates to:
  /// **'The session token and private cached account data will be removed from this device. Your record is kept safe in our cloud account.'**
  String get sessionTokenRemoved;

  /// No description provided for @everythingSecure.
  ///
  /// In en, this message translates to:
  /// **'Everything is secure.\nAny other signed-in devices stay unaffected.'**
  String get everythingSecure;

  /// No description provided for @confirmSignOut.
  ///
  /// In en, this message translates to:
  /// **'Confirm sign out'**
  String get confirmSignOut;

  /// No description provided for @staySignedIn.
  ///
  /// In en, this message translates to:
  /// **'Stay signed in'**
  String get staySignedIn;

  /// No description provided for @signOutFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign out failed. Please try again.'**
  String get signOutFailed;

  /// No description provided for @permanentAccountShutdown.
  ///
  /// In en, this message translates to:
  /// **'PERMANENT ACCOUNT SHUTDOWN'**
  String get permanentAccountShutdown;

  /// No description provided for @deleteYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteYourAccount;

  /// No description provided for @deletionIrreversible.
  ///
  /// In en, this message translates to:
  /// **'This action cannot be undone.\nYour profile, account data and synced learning record will be permanently deleted.'**
  String get deletionIrreversible;

  /// No description provided for @accountToBeDeleted.
  ///
  /// In en, this message translates to:
  /// **'Account to be deleted'**
  String get accountToBeDeleted;

  /// No description provided for @deletionScopeSummary.
  ///
  /// In en, this message translates to:
  /// **'Your profile and account records will be removed. Public lessons already saved on this device stay readable offline and contain no personal data.'**
  String get deletionScopeSummary;

  /// No description provided for @deletionWarning.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your profile and learning record.'**
  String get deletionWarning;

  /// No description provided for @confirmYourPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm your password'**
  String get confirmYourPassword;

  /// No description provided for @enterAccountPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your account password'**
  String get enterAccountPassword;

  /// No description provided for @typeDeleteToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Type DELETE to confirm'**
  String get typeDeleteToConfirm;

  /// No description provided for @typeDelete.
  ///
  /// In en, this message translates to:
  /// **'DELETE'**
  String get typeDelete;

  /// No description provided for @understandPermanent.
  ///
  /// In en, this message translates to:
  /// **'I understand that all my learning data will be permanently destroyed.'**
  String get understandPermanent;

  /// No description provided for @deletingAccount.
  ///
  /// In en, this message translates to:
  /// **'Deleting account...'**
  String get deletingAccount;

  /// No description provided for @permanentlyDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete account'**
  String get permanentlyDeleteAccount;

  /// No description provided for @keepMyAccount.
  ///
  /// In en, this message translates to:
  /// **'Keep my account'**
  String get keepMyAccount;

  /// No description provided for @enterPasswordToContinue.
  ///
  /// In en, this message translates to:
  /// **'Enter your password to continue.'**
  String get enterPasswordToContinue;

  /// No description provided for @typeDeleteToConfirmError.
  ///
  /// In en, this message translates to:
  /// **'Type DELETE to confirm.'**
  String get typeDeleteToConfirmError;

  /// No description provided for @pleaseConfirmPermanent.
  ///
  /// In en, this message translates to:
  /// **'Please confirm that you understand this is permanent.'**
  String get pleaseConfirmPermanent;

  /// No description provided for @noSignedInAccount.
  ///
  /// In en, this message translates to:
  /// **'No signed-in account to delete.'**
  String get noSignedInAccount;

  /// No description provided for @accountAlreadyDeleted.
  ///
  /// In en, this message translates to:
  /// **'This account was already deleted.'**
  String get accountAlreadyDeleted;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get accountDeleted;

  /// No description provided for @accountDeletedLocalCleanupFailed.
  ///
  /// In en, this message translates to:
  /// **'Your account was deleted, but this device could not clear the old session. Open the app again and sign in if asked.'**
  String get accountDeletedLocalCleanupFailed;

  /// No description provided for @deletionTemporarilyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Deletion is temporarily unavailable. {message} Please try again.'**
  String deletionTemporarilyUnavailable(String message);

  /// No description provided for @passwordIncorrect.
  ///
  /// In en, this message translates to:
  /// **'The password is incorrect.'**
  String get passwordIncorrect;

  /// No description provided for @accountNoLongerMatches.
  ///
  /// In en, this message translates to:
  /// **'This account no longer matches the signed-in user.'**
  String get accountNoLongerMatches;

  /// No description provided for @signInAgainBeforeDelete.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again before deleting your account.'**
  String get signInAgainBeforeDelete;

  /// No description provided for @reauthenticationFailed.
  ///
  /// In en, this message translates to:
  /// **'Re-authentication failed.'**
  String get reauthenticationFailed;

  /// No description provided for @yourLearningIdentity.
  ///
  /// In en, this message translates to:
  /// **'YOUR LEARNING IDENTITY'**
  String get yourLearningIdentity;

  /// No description provided for @yourLearningIdentityTitle.
  ///
  /// In en, this message translates to:
  /// **'Your learning identity'**
  String get yourLearningIdentityTitle;

  /// No description provided for @progressTrackingSummary.
  ///
  /// In en, this message translates to:
  /// **'Lesson and quiz progress is synced with your account.'**
  String get progressTrackingSummary;

  /// No description provided for @learningPreferences.
  ///
  /// In en, this message translates to:
  /// **'Learning preferences'**
  String get learningPreferences;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguage;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @offlineDirectories.
  ///
  /// In en, this message translates to:
  /// **'Offline content'**
  String get offlineDirectories;

  /// No description provided for @offlineContentInfo.
  ///
  /// In en, this message translates to:
  /// **'Approved lessons are saved on this device after you open them.'**
  String get offlineContentInfo;

  /// No description provided for @accountAndSecurity.
  ///
  /// In en, this message translates to:
  /// **'Account & security'**
  String get accountAndSecurity;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @changePasswordInfo.
  ///
  /// In en, this message translates to:
  /// **'Use “Forgot password?” on the sign-in screen to reset it.'**
  String get changePasswordInfo;

  /// No description provided for @privacyAndData.
  ///
  /// In en, this message translates to:
  /// **'Privacy & data'**
  String get privacyAndData;

  /// No description provided for @privacyInfo.
  ///
  /// In en, this message translates to:
  /// **'Your profile lives in your own account document and is not shared.'**
  String get privacyInfo;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @editDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Edit display name'**
  String get editDisplayName;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @profileNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Display name must be between 1 and 80 characters.'**
  String get profileNameInvalid;

  /// No description provided for @profileOfflineNotice.
  ///
  /// In en, this message translates to:
  /// **'Showing the account identity stored on this device. Reconnect to load your saved profile.'**
  String get profileOfflineNotice;

  /// No description provided for @guestMode.
  ///
  /// In en, this message translates to:
  /// **'GUEST MODE'**
  String get guestMode;

  /// No description provided for @exploreTheFoundations.
  ///
  /// In en, this message translates to:
  /// **'Explore the foundations'**
  String get exploreTheFoundations;

  /// No description provided for @guestAccess.
  ///
  /// In en, this message translates to:
  /// **'GUEST ACCESS'**
  String get guestAccess;

  /// No description provided for @previewTodayLearningPathLife.
  ///
  /// In en, this message translates to:
  /// **'A preview today.\nA learning path for life.'**
  String get previewTodayLearningPathLife;

  /// No description provided for @upgradeToFreeAccount.
  ///
  /// In en, this message translates to:
  /// **'Create a free account for your own profile and access to every unlocked course.'**
  String get upgradeToFreeAccount;

  /// No description provided for @sixStepsStrongerFoundation.
  ///
  /// In en, this message translates to:
  /// **'Six steps to a stronger foundation'**
  String get sixStepsStrongerFoundation;

  /// No description provided for @noCoursesPublished.
  ///
  /// In en, this message translates to:
  /// **'No courses are published yet.'**
  String get noCoursesPublished;

  /// No description provided for @openNow.
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get openNow;

  /// No description provided for @finishPreviousToUnlock.
  ///
  /// In en, this message translates to:
  /// **'Finish the previous course to unlock'**
  String get finishPreviousToUnlock;

  /// No description provided for @createAccountToUnlock.
  ///
  /// In en, this message translates to:
  /// **'Create an account to unlock'**
  String get createAccountToUnlock;

  /// No description provided for @openBadge.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openBadge;

  /// No description provided for @lockedBadge.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get lockedBadge;

  /// No description provided for @welcomeBackName.
  ///
  /// In en, this message translates to:
  /// **'WELCOME BACK, {name}'**
  String welcomeBackName(String name);

  /// No description provided for @yourLearningPath.
  ///
  /// In en, this message translates to:
  /// **'Your learning path'**
  String get yourLearningPath;

  /// No description provided for @continueLearning.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE LEARNING'**
  String get continueLearning;

  /// No description provided for @continueWithCourse.
  ///
  /// In en, this message translates to:
  /// **'Continue with {course}'**
  String continueWithCourse(String course);

  /// No description provided for @openCourse.
  ///
  /// In en, this message translates to:
  /// **'Open course'**
  String get openCourse;

  /// No description provided for @navLearn.
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get navLearn;

  /// No description provided for @navTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get navTools;

  /// No description provided for @navAiTutor.
  ///
  /// In en, this message translates to:
  /// **'AI Tutor'**
  String get navAiTutor;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @explainItConnectItUnderstandIt.
  ///
  /// In en, this message translates to:
  /// **'EXPLAIN IT. CONNECT IT. UNDERSTAND IT.'**
  String get explainItConnectItUnderstandIt;

  /// No description provided for @yourNetworkingTutor.
  ///
  /// In en, this message translates to:
  /// **'Your networking tutor'**
  String get yourNetworkingTutor;

  /// No description provided for @lessonContextLabel.
  ///
  /// In en, this message translates to:
  /// **'LESSON CONTEXT'**
  String get lessonContextLabel;

  /// No description provided for @aiTutorUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'The AI tutor isn\'t available yet'**
  String get aiTutorUnavailableTitle;

  /// No description provided for @aiTutorUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'This version has no AI service. When the tutor is added it will run locally on your device and answer questions about the lesson you are reading.'**
  String get aiTutorUnavailableBody;

  /// No description provided for @aiTutorPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'No question is sent to an external AI provider in this version, and nothing is simulated as a real answer.'**
  String get aiTutorPrivacyNote;

  /// No description provided for @stillAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'What still works'**
  String get stillAvailableTitle;

  /// No description provided for @stillAvailableBody.
  ///
  /// In en, this message translates to:
  /// **'The course catalog, every approved lesson, offline reading, your profile and the offline subnet calculator all work as normal.'**
  String get stillAvailableBody;

  /// No description provided for @offlineNetworkToolkit.
  ///
  /// In en, this message translates to:
  /// **'YOUR OFFLINE NETWORK TOOLKIT'**
  String get offlineNetworkToolkit;

  /// No description provided for @subnetCalculator.
  ///
  /// In en, this message translates to:
  /// **'Subnet calculator'**
  String get subnetCalculator;

  /// No description provided for @offlineOnDevice.
  ///
  /// In en, this message translates to:
  /// **'100% OFFLINE · ON DEVICE'**
  String get offlineOnDevice;

  /// No description provided for @calculateIpv4Subnet.
  ///
  /// In en, this message translates to:
  /// **'Calculate an IPv4 subnet, inspect binary values, and plan unequal networks with VLSM.'**
  String get calculateIpv4Subnet;

  /// No description provided for @ipv4Subnet.
  ///
  /// In en, this message translates to:
  /// **'IPv4 subnet'**
  String get ipv4Subnet;

  /// No description provided for @ipv4Address.
  ///
  /// In en, this message translates to:
  /// **'IPv4 address'**
  String get ipv4Address;

  /// No description provided for @prefixLengthCidr.
  ///
  /// In en, this message translates to:
  /// **'Prefix length / CIDR'**
  String get prefixLengthCidr;

  /// No description provided for @calculateSubnet.
  ///
  /// In en, this message translates to:
  /// **'Calculate subnet'**
  String get calculateSubnet;

  /// No description provided for @eachOctetMustBeNumber.
  ///
  /// In en, this message translates to:
  /// **'Each octet must be a number from 0 to 255.'**
  String get eachOctetMustBeNumber;

  /// No description provided for @usePrefixBetween.
  ///
  /// In en, this message translates to:
  /// **'Use a prefix between /0 and /32.'**
  String get usePrefixBetween;

  /// No description provided for @noResultsGenerated.
  ///
  /// In en, this message translates to:
  /// **'No results generated. Correct the IP address and prefix. Previous results are hidden to avoid using invalid values.'**
  String get noResultsGenerated;

  /// No description provided for @subnetResults.
  ///
  /// In en, this message translates to:
  /// **'Subnet results'**
  String get subnetResults;

  /// No description provided for @copyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get copyAll;

  /// No description provided for @copiedResults.
  ///
  /// In en, this message translates to:
  /// **'Results copied to the clipboard.'**
  String get copiedResults;

  /// No description provided for @copyFailed.
  ///
  /// In en, this message translates to:
  /// **'The clipboard is not available on this device.'**
  String get copyFailed;

  /// No description provided for @networkAddress.
  ///
  /// In en, this message translates to:
  /// **'Network address'**
  String get networkAddress;

  /// No description provided for @subnetMaskLabel.
  ///
  /// In en, this message translates to:
  /// **'Subnet mask'**
  String get subnetMaskLabel;

  /// No description provided for @wildcardMask.
  ///
  /// In en, this message translates to:
  /// **'Wildcard mask'**
  String get wildcardMask;

  /// No description provided for @usableHostRange.
  ///
  /// In en, this message translates to:
  /// **'Usable host range'**
  String get usableHostRange;

  /// No description provided for @broadcastAddress.
  ///
  /// In en, this message translates to:
  /// **'Broadcast address'**
  String get broadcastAddress;

  /// No description provided for @notAvailableLabel.
  ///
  /// In en, this message translates to:
  /// **'Not applicable'**
  String get notAvailableLabel;

  /// No description provided for @addressesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 address} other{{count} addresses}}'**
  String addressesCount(int count);

  /// No description provided for @usableHostsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 usable host} other{{count} usable hosts}}'**
  String usableHostsCount(int count);

  /// No description provided for @pointToPointNotice.
  ///
  /// In en, this message translates to:
  /// **'/31 point-to-point link: both addresses are usable (RFC 3021).'**
  String get pointToPointNotice;

  /// No description provided for @hostRouteNotice.
  ///
  /// In en, this message translates to:
  /// **'/32 host route: one address, no separate network or broadcast.'**
  String get hostRouteNotice;

  /// No description provided for @binaryConversion.
  ///
  /// In en, this message translates to:
  /// **'Binary conversion'**
  String get binaryConversion;

  /// No description provided for @ipAddress4x8bits.
  ///
  /// In en, this message translates to:
  /// **'IP address · 4 × 8 bits'**
  String get ipAddress4x8bits;

  /// No description provided for @subnetMaskNetworkBits.
  ///
  /// In en, this message translates to:
  /// **'Subnet mask · network bits'**
  String get subnetMaskNetworkBits;

  /// No description provided for @vlsmPlanner.
  ///
  /// In en, this message translates to:
  /// **'VLSM planner'**
  String get vlsmPlanner;

  /// No description provided for @vlsmDescription.
  ///
  /// In en, this message translates to:
  /// **'Split {cidr} into unequal subnets. Enter the usable hosts each subnet needs, separated by commas.'**
  String vlsmDescription(String cidr);

  /// No description provided for @vlsmHostsHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 100, 50, 20, 2'**
  String get vlsmHostsHint;

  /// No description provided for @planSubnets.
  ///
  /// In en, this message translates to:
  /// **'Plan subnets'**
  String get planSubnets;

  /// No description provided for @vlsmHostCountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter whole numbers greater than 0.'**
  String get vlsmHostCountInvalid;

  /// No description provided for @vlsmNoSubnets.
  ///
  /// In en, this message translates to:
  /// **'Enter at least one host requirement.'**
  String get vlsmNoSubnets;

  /// No description provided for @vlsmDoesNotFit.
  ///
  /// In en, this message translates to:
  /// **'{hosts} hosts do not fit inside {cidr}.'**
  String vlsmDoesNotFit(int hosts, String cidr);

  /// No description provided for @vlsmSubnetLabel.
  ///
  /// In en, this message translates to:
  /// **'Subnet {index}'**
  String vlsmSubnetLabel(int index);

  /// No description provided for @vlsmRequiredHosts.
  ///
  /// In en, this message translates to:
  /// **'{count} requested hosts'**
  String vlsmRequiredHosts(int count);

  /// No description provided for @freeAccount.
  ///
  /// In en, this message translates to:
  /// **'FREE ACCOUNT'**
  String get freeAccount;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @fullNameHint.
  ///
  /// In en, this message translates to:
  /// **'Your full name'**
  String get fullNameHint;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// No description provided for @createMyAccount.
  ///
  /// In en, this message translates to:
  /// **'Create my account'**
  String get createMyAccount;

  /// No description provided for @startYourLearningPath.
  ///
  /// In en, this message translates to:
  /// **'Start your learning path'**
  String get startYourLearningPath;

  /// No description provided for @iAgreeTerms.
  ///
  /// In en, this message translates to:
  /// **'I agree to the Terms of Service and Privacy Policy.'**
  String get iAgreeTerms;

  /// No description provided for @termsRequired.
  ///
  /// In en, this message translates to:
  /// **'Please accept the Terms and Privacy Policy to create an account.'**
  String get termsRequired;

  /// No description provided for @accountCreatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Account created successfully.'**
  String get accountCreatedSuccessfully;

  /// No description provided for @accountCreatedProfileNotSynced.
  ///
  /// In en, this message translates to:
  /// **'Account created, but your profile was not synced. '**
  String get accountCreatedProfileNotSynced;

  /// No description provided for @accountCreationFailed.
  ///
  /// In en, this message translates to:
  /// **'Account creation failed.'**
  String get accountCreationFailed;

  /// No description provided for @passwordTooWeak.
  ///
  /// In en, this message translates to:
  /// **'Password is too weak.'**
  String get passwordTooWeak;

  /// No description provided for @passwordMustBe8.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters.'**
  String get passwordMustBe8;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get passwordsDoNotMatch;

  /// No description provided for @pleaseConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password.'**
  String get pleaseConfirmPassword;

  /// No description provided for @pleaseEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter a password.'**
  String get pleaseEnterPassword;

  /// No description provided for @pleaseEnterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get pleaseEnterValidEmail;

  /// No description provided for @pleaseEnterValidEmailShort.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email.'**
  String get pleaseEnterValidEmailShort;

  /// No description provided for @thisEmailAlreadyRegistered.
  ///
  /// In en, this message translates to:
  /// **'This email is already registered.'**
  String get thisEmailAlreadyRegistered;

  /// No description provided for @useAtLeast8Chars.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters, with uppercase and lowercase letters, a number and a symbol.'**
  String get useAtLeast8Chars;

  /// No description provided for @strongPassword.
  ///
  /// In en, this message translates to:
  /// **'12 characters · Strong password'**
  String get strongPassword;

  /// No description provided for @pleaseEnterFullName.
  ///
  /// In en, this message translates to:
  /// **'Please enter your full name.'**
  String get pleaseEnterFullName;

  /// No description provided for @passwordResetNeedsEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address first, then tap “Forgot password?” again.'**
  String get passwordResetNeedsEmail;

  /// No description provided for @passwordResetSent.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for {email}, a password reset link is on its way.'**
  String passwordResetSent(String email);

  /// No description provided for @passwordResetFailed.
  ///
  /// In en, this message translates to:
  /// **'The password reset email could not be sent. Please try again.'**
  String get passwordResetFailed;

  /// No description provided for @moduleDetails.
  ///
  /// In en, this message translates to:
  /// **'MODULE {order} DETAILS'**
  String moduleDetails(String order);

  /// No description provided for @courseContent.
  ///
  /// In en, this message translates to:
  /// **'Course content'**
  String get courseContent;

  /// No description provided for @lessonsInThisModule.
  ///
  /// In en, this message translates to:
  /// **'Lessons in this Module'**
  String get lessonsInThisModule;

  /// No description provided for @noPublishedLessons.
  ///
  /// In en, this message translates to:
  /// **'This course has no published lessons yet.'**
  String get noPublishedLessons;

  /// No description provided for @minRead.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min read'**
  String minRead(int minutes);

  /// No description provided for @accessRestricted.
  ///
  /// In en, this message translates to:
  /// **'Access Restricted'**
  String get accessRestricted;

  /// No description provided for @checkpointPreview.
  ///
  /// In en, this message translates to:
  /// **'CHECKPOINT PREVIEW'**
  String get checkpointPreview;

  /// No description provided for @checkpointPreviewNotice.
  ///
  /// In en, this message translates to:
  /// **'Answer checking is not enabled in this version, so no score is recorded.'**
  String get checkpointPreviewNotice;

  /// No description provided for @viewAssessmentStatus.
  ///
  /// In en, this message translates to:
  /// **'Check availability'**
  String get viewAssessmentStatus;

  /// No description provided for @askAiTutorAboutLesson.
  ///
  /// In en, this message translates to:
  /// **'Ask AI Tutor about this lesson'**
  String get askAiTutorAboutLesson;

  /// No description provided for @guestsCannotTakeAssessments.
  ///
  /// In en, this message translates to:
  /// **'Guests cannot take graded assessments or quizzes.'**
  String get guestsCannotTakeAssessments;

  /// No description provided for @logIn.
  ///
  /// In en, this message translates to:
  /// **'Log In'**
  String get logIn;

  /// No description provided for @pleaseLogInOrCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Please log in or create a free account to access exams.'**
  String get pleaseLogInOrCreateAccount;

  /// No description provided for @requiredCheckpoint.
  ///
  /// In en, this message translates to:
  /// **'REQUIRED CHECKPOINT'**
  String get requiredCheckpoint;

  /// No description provided for @checkpointTitle.
  ///
  /// In en, this message translates to:
  /// **'CHECKPOINT'**
  String get checkpointTitle;

  /// No description provided for @checkpointUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Selected locally — not submitted yet.'**
  String get checkpointUnsaved;

  /// No description provided for @checkpointSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit answer'**
  String get checkpointSubmit;

  /// No description provided for @checkpointSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting answer...'**
  String get checkpointSubmitting;

  /// No description provided for @checkpointSavedCorrect.
  ///
  /// In en, this message translates to:
  /// **'Saved — correct'**
  String get checkpointSavedCorrect;

  /// No description provided for @checkpointSavedIncorrect.
  ///
  /// In en, this message translates to:
  /// **'Saved — incorrect'**
  String get checkpointSavedIncorrect;

  /// No description provided for @checkpointPassed.
  ///
  /// In en, this message translates to:
  /// **'Checkpoint passed'**
  String get checkpointPassed;

  /// No description provided for @checkpointNotPassed.
  ///
  /// In en, this message translates to:
  /// **'Checkpoint not passed'**
  String get checkpointNotPassed;

  /// No description provided for @checkpointAlreadyPassed.
  ///
  /// In en, this message translates to:
  /// **'This checkpoint was already passed.'**
  String get checkpointAlreadyPassed;

  /// No description provided for @checkpointTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get checkpointTryAgain;

  /// No description provided for @checkpointExplanation.
  ///
  /// In en, this message translates to:
  /// **'Explanation'**
  String get checkpointExplanation;

  /// No description provided for @checkpointUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This checkpoint is missing required identifiers and cannot be submitted.'**
  String get checkpointUnavailable;

  /// No description provided for @checkpointErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Your answer was not saved. Check your connection and try again.'**
  String get checkpointErrorNetwork;

  /// No description provided for @checkpointErrorTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server did not respond in time. Your answer was not saved. Try again.'**
  String get checkpointErrorTimeout;

  /// No description provided for @checkpointErrorUnauthenticated.
  ///
  /// In en, this message translates to:
  /// **'Sign in to submit your answer. Your answer was not saved.'**
  String get checkpointErrorUnauthenticated;

  /// No description provided for @checkpointErrorInvalidToken.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Sign in again to submit your answer. Your answer was not saved.'**
  String get checkpointErrorInvalidToken;

  /// No description provided for @checkpointErrorServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The assessment service is temporarily unavailable. Your answer was not saved. Try again.'**
  String get checkpointErrorServiceUnavailable;

  /// No description provided for @checkpointErrorInvalidRequest.
  ///
  /// In en, this message translates to:
  /// **'This answer could not be submitted. Check your selection and try again. Your answer was not saved.'**
  String get checkpointErrorInvalidRequest;

  /// No description provided for @checkpointErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This checkpoint is no longer available in the active lesson content. Reload the lesson and try again.'**
  String get checkpointErrorNotFound;

  /// No description provided for @checkpointErrorIdempotencyConflict.
  ///
  /// In en, this message translates to:
  /// **'This submission conflicted with an earlier request. Select your answer again or reload the lesson.'**
  String get checkpointErrorIdempotencyConflict;

  /// No description provided for @checkpointErrorUnexpectedResponse.
  ///
  /// In en, this message translates to:
  /// **'The server returned an unexpected response. Your answer was not saved. Try again.'**
  String get checkpointErrorUnexpectedResponse;

  /// No description provided for @checkpointErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Your answer could not be submitted and was not saved. Try again.'**
  String get checkpointErrorGeneric;

  /// No description provided for @lessonCouldNotBeLoaded.
  ///
  /// In en, this message translates to:
  /// **'This lesson could not be loaded.'**
  String get lessonCouldNotBeLoaded;

  /// No description provided for @noPublishedContent.
  ///
  /// In en, this message translates to:
  /// **'This lesson has no published content yet.'**
  String get noPublishedContent;

  /// No description provided for @videoLesson.
  ///
  /// In en, this message translates to:
  /// **'VIDEO LESSON'**
  String get videoLesson;

  /// No description provided for @courseLabel.
  ///
  /// In en, this message translates to:
  /// **'COURSE {order} · {title}'**
  String courseLabel(String order, String title);

  /// No description provided for @lessonOf.
  ///
  /// In en, this message translates to:
  /// **'LESSON {order} OF {total}'**
  String lessonOf(int order, int total);

  /// No description provided for @contentVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Content version {version}'**
  String contentVersionLabel(String version);

  /// No description provided for @offlineCopyNotice.
  ///
  /// In en, this message translates to:
  /// **'Offline copy of content version {version}.'**
  String offlineCopyNotice(String version);

  /// No description provided for @offlineNoContent.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline and nothing is saved on this device yet. Reconnect to load the lessons.'**
  String get offlineNoContent;

  /// No description provided for @contentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This content isn\'t available right now. Pull to refresh or try again.'**
  String get contentUnavailable;

  /// No description provided for @aiTutorLessonContext.
  ///
  /// In en, this message translates to:
  /// **'{course}\nLesson {order} · {lesson}'**
  String aiTutorLessonContext(String course, int order, String lesson);

  /// No description provided for @assessmentUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Graded checkpoints aren\'t available yet'**
  String get assessmentUnavailableTitle;

  /// No description provided for @assessmentUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'This version lets you read every approved lesson, but it cannot grade checkpoint answers or record quiz results.'**
  String get assessmentUnavailableBody;

  /// No description provided for @backToLesson.
  ///
  /// In en, this message translates to:
  /// **'Back to lesson'**
  String get backToLesson;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @lessonsAndMinutes.
  ///
  /// In en, this message translates to:
  /// **'{lessons} lessons · {minutes} min'**
  String lessonsAndMinutes(int lessons, int minutes);

  /// No description provided for @lessonQuizTitle.
  ///
  /// In en, this message translates to:
  /// **'Lesson quiz'**
  String get lessonQuizTitle;

  /// No description provided for @finalQuizTitle.
  ///
  /// In en, this message translates to:
  /// **'Final quiz'**
  String get finalQuizTitle;

  /// No description provided for @lessonQuizCardBody.
  ///
  /// In en, this message translates to:
  /// **'Answer the lesson quiz before the timer ends. Only saved answers count.'**
  String get lessonQuizCardBody;

  /// No description provided for @finalQuizCardBody.
  ///
  /// In en, this message translates to:
  /// **'Take the course final quiz before the timer ends. Only saved answers count.'**
  String get finalQuizCardBody;

  /// No description provided for @quizStart.
  ///
  /// In en, this message translates to:
  /// **'Start quiz'**
  String get quizStart;

  /// No description provided for @quizUnavailableIdentifier.
  ///
  /// In en, this message translates to:
  /// **'This quiz isn\'t available because its identifier is missing.'**
  String get quizUnavailableIdentifier;

  /// No description provided for @quizLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading quiz...'**
  String get quizLoading;

  /// No description provided for @quizLoadingQuestion.
  ///
  /// In en, this message translates to:
  /// **'Loading question...'**
  String get quizLoadingQuestion;

  /// No description provided for @quizQuestionProgress.
  ///
  /// In en, this message translates to:
  /// **'Question {current} of {total}'**
  String quizQuestionProgress(int current, int total);

  /// No description provided for @quizTimeRemaining.
  ///
  /// In en, this message translates to:
  /// **'Time left: {time}'**
  String quizTimeRemaining(String time);

  /// No description provided for @quizTypeMultipleChoice.
  ///
  /// In en, this message translates to:
  /// **'MULTIPLE CHOICE'**
  String get quizTypeMultipleChoice;

  /// No description provided for @quizTypeTrueFalse.
  ///
  /// In en, this message translates to:
  /// **'TRUE / FALSE'**
  String get quizTypeTrueFalse;

  /// No description provided for @quizChooseAnswer.
  ///
  /// In en, this message translates to:
  /// **'Select an answer, then save it.'**
  String get quizChooseAnswer;

  /// No description provided for @quizUnsavedSelection.
  ///
  /// In en, this message translates to:
  /// **'Selected locally — not saved yet.'**
  String get quizUnsavedSelection;

  /// No description provided for @quizSaveAnswer.
  ///
  /// In en, this message translates to:
  /// **'Save answer'**
  String get quizSaveAnswer;

  /// No description provided for @quizSavingAnswer.
  ///
  /// In en, this message translates to:
  /// **'Saving answer...'**
  String get quizSavingAnswer;

  /// No description provided for @quizAnswerSaved.
  ///
  /// In en, this message translates to:
  /// **'Answer saved'**
  String get quizAnswerSaved;

  /// No description provided for @quizPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get quizPrevious;

  /// No description provided for @quizNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get quizNext;

  /// No description provided for @quizFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish quiz'**
  String get quizFinish;

  /// No description provided for @quizFinishing.
  ///
  /// In en, this message translates to:
  /// **'Finishing...'**
  String get quizFinishing;

  /// No description provided for @quizBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get quizBack;

  /// No description provided for @quizRefreshStatus.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get quizRefreshStatus;

  /// No description provided for @quizStay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get quizStay;

  /// No description provided for @quizDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get quizDiscard;

  /// No description provided for @quizDiscardSelectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved selection?'**
  String get quizDiscardSelectionTitle;

  /// No description provided for @quizDiscardSelectionBody.
  ///
  /// In en, this message translates to:
  /// **'Your selected answer hasn\'t been saved yet. If you leave this question, the selection will be lost.'**
  String get quizDiscardSelectionBody;

  /// No description provided for @quizFinishUnsavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Finish without saving?'**
  String get quizFinishUnsavedTitle;

  /// No description provided for @quizFinishUnsavedBody.
  ///
  /// In en, this message translates to:
  /// **'You have an unsaved selection on this question. Finishing now grades only answers the server has saved.'**
  String get quizFinishUnsavedBody;

  /// No description provided for @quizFinishWithoutSaving.
  ///
  /// In en, this message translates to:
  /// **'Finish without saving'**
  String get quizFinishWithoutSaving;

  /// No description provided for @quizVerifyingStatus.
  ///
  /// In en, this message translates to:
  /// **'Checking your quiz status with the server...'**
  String get quizVerifyingStatus;

  /// No description provided for @quizConnectionRequired.
  ///
  /// In en, this message translates to:
  /// **'Connection required'**
  String get quizConnectionRequired;

  /// No description provided for @quizTerminalTitle.
  ///
  /// In en, this message translates to:
  /// **'Quiz submitted'**
  String get quizTerminalTitle;

  /// No description provided for @quizTerminalBody.
  ///
  /// In en, this message translates to:
  /// **'Your answers were submitted and graded by the server.'**
  String get quizTerminalBody;

  /// No description provided for @quizTerminalExpiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Time expired'**
  String get quizTerminalExpiredTitle;

  /// No description provided for @quizTerminalExpiredBody.
  ///
  /// In en, this message translates to:
  /// **'Time ran out. The server finalized your attempt using the answers already saved.'**
  String get quizTerminalExpiredBody;

  /// No description provided for @quizErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Check your connection and try again.'**
  String get quizErrorNetwork;

  /// No description provided for @quizErrorTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to respond. Try again.'**
  String get quizErrorTimeout;

  /// No description provided for @quizErrorUnauthenticated.
  ///
  /// In en, this message translates to:
  /// **'Sign in to take a quiz.'**
  String get quizErrorUnauthenticated;

  /// No description provided for @quizErrorInvalidToken.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Sign in again to continue.'**
  String get quizErrorInvalidToken;

  /// No description provided for @quizErrorForbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have access to this quiz right now.'**
  String get quizErrorForbidden;

  /// No description provided for @quizErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This quiz isn\'t available in the active content.'**
  String get quizErrorNotFound;

  /// No description provided for @quizErrorConflict.
  ///
  /// In en, this message translates to:
  /// **'The quiz state changed. Refresh or try again.'**
  String get quizErrorConflict;

  /// No description provided for @quizErrorCooldown.
  ///
  /// In en, this message translates to:
  /// **'This quiz is temporarily unavailable. Try again after the cooldown.'**
  String get quizErrorCooldown;

  /// No description provided for @quizErrorRevisionConflict.
  ///
  /// In en, this message translates to:
  /// **'Your answer changed on the server. The question was refreshed; choose your answer again.'**
  String get quizErrorRevisionConflict;

  /// No description provided for @quizErrorIdempotencyConflict.
  ///
  /// In en, this message translates to:
  /// **'This request conflicted with a previous attempt. Choose your answer again.'**
  String get quizErrorIdempotencyConflict;

  /// No description provided for @quizErrorServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The assessment service is temporarily unavailable. Try again.'**
  String get quizErrorServiceUnavailable;

  /// No description provided for @quizErrorInvalidRequest.
  ///
  /// In en, this message translates to:
  /// **'This request couldn\'t be completed. Check the quiz and try again.'**
  String get quizErrorInvalidRequest;

  /// No description provided for @quizErrorUnexpectedResponse.
  ///
  /// In en, this message translates to:
  /// **'The server returned an unexpected response. Try again.'**
  String get quizErrorUnexpectedResponse;

  /// No description provided for @quizErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'The quiz request couldn\'t be completed. Try again.'**
  String get quizErrorGeneric;

  /// No description provided for @quizResultTitle.
  ///
  /// In en, this message translates to:
  /// **'Quiz result'**
  String get quizResultTitle;

  /// No description provided for @quizResultPassed.
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get quizResultPassed;

  /// No description provided for @quizResultFailed.
  ///
  /// In en, this message translates to:
  /// **'Not passed'**
  String get quizResultFailed;

  /// No description provided for @quizResultScoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get quizResultScoreLabel;

  /// No description provided for @quizResultCorrectCount.
  ///
  /// In en, this message translates to:
  /// **'{correct} of {total} correct'**
  String quizResultCorrectCount(int correct, int total);

  /// No description provided for @quizResultFinalizedAt.
  ///
  /// In en, this message translates to:
  /// **'Finalized at'**
  String get quizResultFinalizedAt;

  /// No description provided for @quizResultReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Answer review'**
  String get quizResultReviewTitle;

  /// No description provided for @quizResultQuestionLabel.
  ///
  /// In en, this message translates to:
  /// **'Question {number}'**
  String quizResultQuestionLabel(int number);

  /// No description provided for @quizResultYourAnswer.
  ///
  /// In en, this message translates to:
  /// **'Your answer'**
  String get quizResultYourAnswer;

  /// No description provided for @quizResultCorrectAnswer.
  ///
  /// In en, this message translates to:
  /// **'Correct answer'**
  String get quizResultCorrectAnswer;

  /// No description provided for @quizResultNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'Not answered'**
  String get quizResultNoAnswer;

  /// No description provided for @quizResultCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get quizResultCorrect;

  /// No description provided for @quizResultIncorrect.
  ///
  /// In en, this message translates to:
  /// **'Incorrect'**
  String get quizResultIncorrect;

  /// No description provided for @quizResultExplanation.
  ///
  /// In en, this message translates to:
  /// **'Explanation'**
  String get quizResultExplanation;

  /// No description provided for @quizResultNoExplanation.
  ///
  /// In en, this message translates to:
  /// **'No explanation available.'**
  String get quizResultNoExplanation;

  /// No description provided for @quizResultNoReview.
  ///
  /// In en, this message translates to:
  /// **'No review items were returned.'**
  String get quizResultNoReview;

  /// No description provided for @progressTitle.
  ///
  /// In en, this message translates to:
  /// **'Your progress'**
  String get progressTitle;

  /// No description provided for @progressLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading progress...'**
  String get progressLoading;

  /// No description provided for @progressUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Progress isn\'t available right now. Try again.'**
  String get progressUnavailable;

  /// No description provided for @progressEmpty.
  ///
  /// In en, this message translates to:
  /// **'No progress has been recorded yet.'**
  String get progressEmpty;

  /// No description provided for @progressCompletedLessonsCount.
  ///
  /// In en, this message translates to:
  /// **'Completed lessons: {count}'**
  String progressCompletedLessonsCount(int count);

  /// No description provided for @progressPassedQuizzesCount.
  ///
  /// In en, this message translates to:
  /// **'Passed quizzes: {count}'**
  String progressPassedQuizzesCount(int count);

  /// No description provided for @progressSummaryLessons.
  ///
  /// In en, this message translates to:
  /// **'{completed} of {total} lessons completed'**
  String progressSummaryLessons(int completed, int total);

  /// No description provided for @progressStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get progressStatusInProgress;

  /// No description provided for @progressStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get progressStatusCompleted;

  /// No description provided for @progressLessonCheckpointPassed.
  ///
  /// In en, this message translates to:
  /// **'Checkpoint passed'**
  String get progressLessonCheckpointPassed;

  /// No description provided for @progressLessonCheckpointPending.
  ///
  /// In en, this message translates to:
  /// **'Checkpoint not passed'**
  String get progressLessonCheckpointPending;

  /// No description provided for @progressLessonQuizPassed.
  ///
  /// In en, this message translates to:
  /// **'Lesson quiz passed'**
  String get progressLessonQuizPassed;

  /// No description provided for @progressLessonQuizPending.
  ///
  /// In en, this message translates to:
  /// **'Lesson quiz not passed'**
  String get progressLessonQuizPending;

  /// No description provided for @progressLessonCompleted.
  ///
  /// In en, this message translates to:
  /// **'Lesson completed'**
  String get progressLessonCompleted;

  /// No description provided for @progressFinalBestScore.
  ///
  /// In en, this message translates to:
  /// **'Best final score: {correct} of {total}'**
  String progressFinalBestScore(int correct, int total);

  /// No description provided for @progressQuizBestPercent.
  ///
  /// In en, this message translates to:
  /// **'Best score: {percent}%'**
  String progressQuizBestPercent(int percent);

  /// No description provided for @progressQuizAttemptsUsed.
  ///
  /// In en, this message translates to:
  /// **'Attempts used this cycle: {used}'**
  String progressQuizAttemptsUsed(int used);

  /// No description provided for @progressQuizCooldownUntil.
  ///
  /// In en, this message translates to:
  /// **'Next attempt after {time}'**
  String progressQuizCooldownUntil(String time);

  /// No description provided for @progressQuizPassed.
  ///
  /// In en, this message translates to:
  /// **'Final quiz passed'**
  String get progressQuizPassed;

  /// No description provided for @progressQuizNotPassed.
  ///
  /// In en, this message translates to:
  /// **'Final quiz not passed'**
  String get progressQuizNotPassed;

  /// No description provided for @aiTutorTitle.
  ///
  /// In en, this message translates to:
  /// **'Networking Tutor'**
  String get aiTutorTitle;

  /// No description provided for @aiTutorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local tutor grounded in approved course content'**
  String get aiTutorSubtitle;

  /// No description provided for @aiTutorGeneralMode.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get aiTutorGeneralMode;

  /// No description provided for @aiTutorCourseMode.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get aiTutorCourseMode;

  /// No description provided for @aiTutorInputHint.
  ///
  /// In en, this message translates to:
  /// **'Ask about networking...'**
  String get aiTutorInputHint;

  /// No description provided for @aiTutorSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get aiTutorSend;

  /// No description provided for @aiTutorThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking...'**
  String get aiTutorThinking;

  /// No description provided for @aiTutorBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Tutor paused during quizzes'**
  String get aiTutorBlockedTitle;

  /// No description provided for @aiTutorBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'AI chat is hidden while a quiz is in progress. Finish or leave the quiz to continue.'**
  String get aiTutorBlockedBody;

  /// No description provided for @aiTutorErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the tutor. Check connectivity and try again.'**
  String get aiTutorErrorNetwork;

  /// No description provided for @aiTutorErrorUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The tutor is temporarily unavailable. Try again later.'**
  String get aiTutorErrorUnavailable;

  /// No description provided for @aiTutorErrorBusy.
  ///
  /// In en, this message translates to:
  /// **'You\'re sending messages too quickly. Wait a moment and try again.'**
  String get aiTutorErrorBusy;

  /// No description provided for @aiTutorErrorAuth.
  ///
  /// In en, this message translates to:
  /// **'Sign in to use the AI tutor.'**
  String get aiTutorErrorAuth;

  /// No description provided for @aiTutorErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'The tutor couldn\'t answer that request.'**
  String get aiTutorErrorGeneric;

  /// No description provided for @aiTutorRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get aiTutorRetry;

  /// No description provided for @aiTutorSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get aiTutorSources;

  /// No description provided for @aiTutorNotGrounded.
  ///
  /// In en, this message translates to:
  /// **'Not found in approved course content'**
  String get aiTutorNotGrounded;

  /// No description provided for @aiTutorEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask your first question'**
  String get aiTutorEmptyTitle;

  /// No description provided for @aiTutorEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Answers come only from approved lessons and show their source sections.'**
  String get aiTutorEmptyBody;

  /// No description provided for @aiTutorSuggestion1.
  ///
  /// In en, this message translates to:
  /// **'What are the private IPv4 address ranges?'**
  String get aiTutorSuggestion1;

  /// No description provided for @aiTutorSuggestion2.
  ///
  /// In en, this message translates to:
  /// **'How does DHCP work?'**
  String get aiTutorSuggestion2;

  /// No description provided for @aiTutorSuggestion3.
  ///
  /// In en, this message translates to:
  /// **'How does a switch forward frames using MAC addresses?'**
  String get aiTutorSuggestion3;

  /// No description provided for @aiTutorPrivacyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Chat history is kept in memory only for this session and is cleared on sign-out.'**
  String get aiTutorPrivacyUpdated;

  /// No description provided for @aiTutorClear.
  ///
  /// In en, this message translates to:
  /// **'Clear chat'**
  String get aiTutorClear;

  /// No description provided for @aiTutorYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get aiTutorYou;

  /// No description provided for @aiTutorAssistant.
  ///
  /// In en, this message translates to:
  /// **'Tutor'**
  String get aiTutorAssistant;

  /// No description provided for @aiTutorModelGrounded.
  ///
  /// In en, this message translates to:
  /// **'Grounded answer from approved lessons'**
  String get aiTutorModelGrounded;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
