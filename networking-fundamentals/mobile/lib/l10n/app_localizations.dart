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

  /// No description provided for @progressTrackingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Progress tracking is not available in this version yet. Your reading history is not scored or synced.'**
  String get progressTrackingUnavailable;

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
