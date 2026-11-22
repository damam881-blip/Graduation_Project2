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

  /// Welcome screen eyebrow label
  ///
  /// In en, this message translates to:
  /// **'YOUR NETWORKING LEARNING SPACE'**
  String get yourNetworkingLearningSpace;

  /// App/course title
  ///
  /// In en, this message translates to:
  /// **'Networking Fundamentals'**
  String get networkingFundamentals;

  /// Welcome screen tagline
  ///
  /// In en, this message translates to:
  /// **'LEARN Â· PRACTICE Â· CONNECT'**
  String get learnPracticeConnect;

  /// Welcome hero headline
  ///
  /// In en, this message translates to:
  /// **'Understand the network.\nBuild your future.'**
  String get understandNetworkBuildFuture;

  /// Welcome hero subtitle
  ///
  /// In en, this message translates to:
  /// **'Six connected courses. Hands-on tools. An AI tutor that helps the concepts click.'**
  String get sixConnectedCourses;

  /// Diagram badge
  ///
  /// In en, this message translates to:
  /// **'LAN TO WAN'**
  String get lanToWan;

  /// Diagram node label
  ///
  /// In en, this message translates to:
  /// **'Laptop'**
  String get laptop;

  /// Diagram node label
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchLabel;

  /// Diagram node label
  ///
  /// In en, this message translates to:
  /// **'Router'**
  String get router;

  /// Diagram IP range
  ///
  /// In en, this message translates to:
  /// **'192.168.10.0/24 â†’ 192.168.20.0/24'**
  String get ipRange;

  /// Diagram caption
  ///
  /// In en, this message translates to:
  /// **'A router forwards packets between networks.'**
  String get routerForwardsPackets;

  /// Welcome primary CTA
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue'**
  String get signInToContinue;

  /// Welcome secondary CTA
  ///
  /// In en, this message translates to:
  /// **'Create a free account'**
  String get createFreeAccount;

  /// Welcome tertiary CTA
  ///
  /// In en, this message translates to:
  /// **'Explore as a guest'**
  String get exploreAsGuest;

  /// Welcome footer
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to our Terms and Privacy Policy.'**
  String get termsPrivacy;

  /// Login screen header
  ///
  /// In en, this message translates to:
  /// **'NETWORKING FUNDAMENTALS'**
  String get networkingFundamentalsUpper;

  /// Login headline
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// Login subtitle
  ///
  /// In en, this message translates to:
  /// **'Pick up where your learning left off.'**
  String get pickUpWhereLeftOff;

  /// Login tab label
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTab;

  /// Login tab label
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccountTab;

  /// Email field label
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddress;

  /// Email field hint
  ///
  /// In en, this message translates to:
  /// **'sara.ahmed@example.com'**
  String get emailHint;

  /// Password field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// Forgot password link
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// Login submit button
  ///
  /// In en, this message translates to:
  /// **'Sign in securely'**
  String get signInSecurely;

  /// Login security note
  ///
  /// In en, this message translates to:
  /// **'Encrypted connection. Your password stays private.'**
  String get encryptedConnection;

  /// Login divider label
  ///
  /// In en, this message translates to:
  /// **'OR KEEP EXPLORING'**
  String get orKeepExploring;

  /// Login guest button
  ///
  /// In en, this message translates to:
  /// **'Continue as guest'**
  String get continueAsGuest;

  /// Login info card title
  ///
  /// In en, this message translates to:
  /// **'New to networking?'**
  String get newToNetworking;

  /// Login info card body
  ///
  /// In en, this message translates to:
  /// **'Create an account to save progress and unlock quizzes.'**
  String get createAccountToSaveProgress;

  /// Validation: empty email
  ///
  /// In en, this message translates to:
  /// **'Please enter your email.'**
  String get enterEmail;

  /// Validation: invalid email
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email.'**
  String get enterValidEmail;

  /// Validation: empty password
  ///
  /// In en, this message translates to:
  /// **'Please enter your password.'**
  String get enterPassword;

  /// Auth error: bad credentials
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get incorrectEmailOrPassword;

  /// Auth error: invalid email
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get validEmailRequired;

  /// Auth error: disabled
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get accountDisabled;

  /// Auth error: rate limited
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get tooManyAttempts;

  /// Auth error: network
  ///
  /// In en, this message translates to:
  /// **'Cannot connect to the Firebase Emulator.'**
  String get cannotConnectEmulator;

  /// Auth error: generic
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed.'**
  String get signInFailed;

  /// Profile provisioning warning
  ///
  /// In en, this message translates to:
  /// **'Signed in, but your profile was not synced. {message}'**
  String profileSyncWarning(String message);

  /// Profile provisioning retry warning
  ///
  /// In en, this message translates to:
  /// **'Profile sync still failing. {message}'**
  String profileSyncStillFailing(String message);

  /// Generic error
  ///
  /// In en, this message translates to:
  /// **'Unexpected error: {error}'**
  String unexpectedError(String error);

  /// Retry button label
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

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
  /// **'The session token and private cached chats will be removed from this device. Your record is kept safe in our cloud account.'**
  String get sessionTokenRemoved;

  /// No description provided for @everythingSecure.
  ///
  /// In en, this message translates to:
  /// **'Everything is secure.\nAll pending syncs will be safely processed on next login.'**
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
  /// **'This action cannot be undone.\nYour profile, course progress, quiz history, and all saved notes will be permanently deleted.'**
  String get deletionIrreversible;

  /// No description provided for @accountToBeDeleted.
  ///
  /// In en, this message translates to:
  /// **'Account to be deleted'**
  String get accountToBeDeleted;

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

  /// No description provided for @verifiedAccount.
  ///
  /// In en, this message translates to:
  /// **'Verified account'**
  String get verifiedAccount;

  /// No description provided for @completedCourses.
  ///
  /// In en, this message translates to:
  /// **'{completed} / {total} completed'**
  String completedCourses(int completed, int total);

  /// No description provided for @lessonsFinished.
  ///
  /// In en, this message translates to:
  /// **'{count} lessons finished'**
  String lessonsFinished(int count);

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

  /// No description provided for @learningCurriculum.
  ///
  /// In en, this message translates to:
  /// **'Learning curriculum'**
  String get learningCurriculum;

  /// No description provided for @offlineDirectories.
  ///
  /// In en, this message translates to:
  /// **'Offline directories'**
  String get offlineDirectories;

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

  /// No description provided for @privacyAndData.
  ///
  /// In en, this message translates to:
  /// **'Privacy & data'**
  String get privacyAndData;

  /// No description provided for @lastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated {months} months ago'**
  String lastUpdated(int months);

  /// No description provided for @progressSecured.
  ///
  /// In en, this message translates to:
  /// **'Your progress is secured.\nLast synced: Today at {time}.'**
  String progressSecured(String time);

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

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
  /// **'Upgrade to a free account for all 6 courses, saved progress, quizzes and your AI tutor.'**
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

  /// No description provided for @welcomeBackSara.
  ///
  /// In en, this message translates to:
  /// **'WELCOME BACK, SARA'**
  String get welcomeBackSara;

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

  /// No description provided for @resumeLesson.
  ///
  /// In en, this message translates to:
  /// **'Resume lesson'**
  String get resumeLesson;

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

  /// No description provided for @thisCourse.
  ///
  /// In en, this message translates to:
  /// **'This course'**
  String get thisCourse;

  /// No description provided for @generalChat.
  ///
  /// In en, this message translates to:
  /// **'General chat'**
  String get generalChat;

  /// No description provided for @courseContextAttached.
  ///
  /// In en, this message translates to:
  /// **'COURSE CONTEXT ATTACHED'**
  String get courseContextAttached;

  /// No description provided for @freshNetworkingConversation.
  ///
  /// In en, this message translates to:
  /// **'A fresh networking conversation. No lesson context attached. Ask about any networking concept.'**
  String get freshNetworkingConversation;

  /// No description provided for @networkingTutor.
  ///
  /// In en, this message translates to:
  /// **'NETWORKING TUTOR'**
  String get networkingTutor;

  /// No description provided for @askNetworkingQuestion.
  ///
  /// In en, this message translates to:
  /// **'Ask a networking question...'**
  String get askNetworkingQuestion;

  /// No description provided for @focusModeIsOn.
  ///
  /// In en, this message translates to:
  /// **'Focus mode is on'**
  String get focusModeIsOn;

  /// No description provided for @assessmentActiveChatsPaused.
  ///
  /// In en, this message translates to:
  /// **'Your assessment is active. General and course chats are paused to keep every attempt fair.'**
  String get assessmentActiveChatsPaused;

  /// No description provided for @tutorUnavailableDuringQuizzes.
  ///
  /// In en, this message translates to:
  /// **'Tutor unavailable during active quizzes'**
  String get tutorUnavailableDuringQuizzes;

  /// No description provided for @canChatAfterQuizSubmitted.
  ///
  /// In en, this message translates to:
  /// **'You can chat again after your quiz is submitted or the timer expires. Switching languages will not remove this restriction.'**
  String get canChatAfterQuizSubmitted;

  /// No description provided for @ipv4AssessmentActive.
  ///
  /// In en, this message translates to:
  /// **'IPv4 assessment active'**
  String get ipv4AssessmentActive;

  /// No description provided for @returnToMyQuiz.
  ///
  /// In en, this message translates to:
  /// **'Return to my quiz'**
  String get returnToMyQuiz;

  /// No description provided for @tutorPausedDuringQuiz.
  ///
  /// In en, this message translates to:
  /// **'Tutor paused during your quiz'**
  String get tutorPausedDuringQuiz;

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
  /// **'100% OFFLINE • ON DEVICE'**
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

  /// No description provided for @addressesCount.
  ///
  /// In en, this message translates to:
  /// **'• {count} addresses'**
  String addressesCount(int count);

  /// No description provided for @usableHostsCount.
  ///
  /// In en, this message translates to:
  /// **'• {count} usable hosts'**
  String usableHostsCount(int count);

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
  /// **'Subnet mask · Network bits'**
  String get subnetMaskNetworkBits;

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

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneNumber;

  /// No description provided for @locationCountry.
  ///
  /// In en, this message translates to:
  /// **'Location / Country'**
  String get locationCountry;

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

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'+20 1012345678'**
  String get phoneHint;

  /// No description provided for @locationHint.
  ///
  /// In en, this message translates to:
  /// **'Cairo, Egypt'**
  String get locationHint;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'••••••••••••'**
  String get passwordHint;

  /// No description provided for @pleaseEnterFullName.
  ///
  /// In en, this message translates to:
  /// **'Please enter your full name.'**
  String get pleaseEnterFullName;

  /// No description provided for @courseAllLessonsComplete.
  ///
  /// In en, this message translates to:
  /// **'COURSE 03 · ALL 5 LESSONS COMPLETE'**
  String get courseAllLessonsComplete;

  /// No description provided for @ipv4Assessment.
  ///
  /// In en, this message translates to:
  /// **'IPv4 assessment'**
  String get ipv4Assessment;

  /// No description provided for @questionLabel.
  ///
  /// In en, this message translates to:
  /// **'QUESTION'**
  String get questionLabel;

  /// No description provided for @serverSyncedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Server-synced · just now'**
  String get serverSyncedJustNow;

  /// No description provided for @timeLimitAutoSubmit.
  ///
  /// In en, this message translates to:
  /// **'Time limit: 15 minutes · Auto-submit at 00:00'**
  String get timeLimitAutoSubmit;

  /// No description provided for @multipleChoice.
  ///
  /// In en, this message translates to:
  /// **'MULTIPLE CHOICE'**
  String get multipleChoice;

  /// No description provided for @notSavedYet.
  ///
  /// In en, this message translates to:
  /// **'Not saved yet'**
  String get notSavedYet;

  /// No description provided for @selectOneAnswer.
  ///
  /// In en, this message translates to:
  /// **'Select one answer · 1 point'**
  String get selectOneAnswer;

  /// No description provided for @savingLatestAnswer.
  ///
  /// In en, this message translates to:
  /// **'Saving your latest answer...'**
  String get savingLatestAnswer;

  /// No description provided for @answersSavedProgress.
  ///
  /// In en, this message translates to:
  /// **'{saved} of {total} answers saved. Stay on this screen until sync completes.'**
  String answersSavedProgress(int saved, int total);

  /// No description provided for @legendSavedCurrentUnanswered.
  ///
  /// In en, this message translates to:
  /// **'Green: saved · Blue: current · Outline: unanswered'**
  String get legendSavedCurrentUnanswered;

  /// No description provided for @nextQuestion.
  ///
  /// In en, this message translates to:
  /// **'Next question'**
  String get nextQuestion;

  /// No description provided for @goToSubmission.
  ///
  /// In en, this message translates to:
  /// **'Go to submission'**
  String get goToSubmission;

  /// No description provided for @previousQuestion.
  ///
  /// In en, this message translates to:
  /// **'Previous question'**
  String get previousQuestion;

  /// No description provided for @aiTutorUnavailableDuringQuiz.
  ///
  /// In en, this message translates to:
  /// **'AI Tutor and learning tools are unavailable during this quiz.'**
  String get aiTutorUnavailableDuringQuiz;

  /// No description provided for @ipv4AssessmentEvaluation.
  ///
  /// In en, this message translates to:
  /// **'IPv4 assessment · Evaluation'**
  String get ipv4AssessmentEvaluation;

  /// No description provided for @correctUnlocked.
  ///
  /// In en, this message translates to:
  /// **'{correct} correct • Unlocked {percent}%'**
  String correctUnlocked(int correct, int percent);

  /// No description provided for @incorrectUnansweredCompleted.
  ///
  /// In en, this message translates to:
  /// **'{incorrect} incorrect • Unanswered {unanswered} • Completed {completed} of {total}'**
  String incorrectUnansweredCompleted(
    int incorrect,
    int unanswered,
    int completed,
    int total,
  );

  /// No description provided for @unlockedRoutingEssentials.
  ///
  /// In en, this message translates to:
  /// **'You\'ve unlocked Routing essentials!'**
  String get unlockedRoutingEssentials;

  /// No description provided for @metPassingThreshold.
  ///
  /// In en, this message translates to:
  /// **'You\'ve met the 70% minimum passing threshold required to move to the next course.'**
  String get metPassingThreshold;

  /// No description provided for @startRoutingEssentials.
  ///
  /// In en, this message translates to:
  /// **'Start Routing essentials'**
  String get startRoutingEssentials;

  /// No description provided for @reviewEveryAnswer.
  ///
  /// In en, this message translates to:
  /// **'Review every answer'**
  String get reviewEveryAnswer;

  /// No description provided for @tenQuestions.
  ///
  /// In en, this message translates to:
  /// **'10 questions'**
  String get tenQuestions;

  /// No description provided for @breakdownOfAnswers.
  ///
  /// In en, this message translates to:
  /// **'This is a breakdown of all 10 answers. Pay close attention to any incorrect answers.'**
  String get breakdownOfAnswers;

  /// No description provided for @returnToLearningPath.
  ///
  /// In en, this message translates to:
  /// **'Return to learning path'**
  String get returnToLearningPath;

  /// No description provided for @yourAnswer.
  ///
  /// In en, this message translates to:
  /// **'Your answer:'**
  String get yourAnswer;

  /// No description provided for @correctAnswer.
  ///
  /// In en, this message translates to:
  /// **'Correct answer:'**
  String get correctAnswer;

  /// No description provided for @allAnswersSaved.
  ///
  /// In en, this message translates to:
  /// **'All 10 answers are saved'**
  String get allAnswersSaved;

  /// No description provided for @continueReviewing.
  ///
  /// In en, this message translates to:
  /// **'Continue reviewing'**
  String get continueReviewing;

  /// No description provided for @lastSyncedSafe.
  ///
  /// In en, this message translates to:
  /// **'Last synced at 09:41:12. You can submit safely.'**
  String get lastSyncedSafe;

  /// No description provided for @readyToSubmitAnswers.
  ///
  /// In en, this message translates to:
  /// **'Ready to submit 10 answers?'**
  String get readyToSubmitAnswers;

  /// No description provided for @submitQuiz.
  ///
  /// In en, this message translates to:
  /// **'Submit quiz'**
  String get submitQuiz;

  /// No description provided for @attemptFinalScoreUnlocks.
  ///
  /// In en, this message translates to:
  /// **'Your attempt will be final. A score of 70% or higher unlocks Routing essentials.'**
  String get attemptFinalScoreUnlocks;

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

  /// No description provided for @answerCorrectlyToComplete.
  ///
  /// In en, this message translates to:
  /// **'Answer correctly to complete this lesson. Unlimited attempts.'**
  String get answerCorrectlyToComplete;

  /// No description provided for @askAiTutorAboutLesson.
  ///
  /// In en, this message translates to:
  /// **'Ask AI Tutor about this lesson'**
  String get askAiTutorAboutLesson;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @checkAnswer.
  ///
  /// In en, this message translates to:
  /// **'Check answer'**
  String get checkAnswer;

  /// No description provided for @completeCheckpointToContinue.
  ///
  /// In en, this message translates to:
  /// **'Complete checkpoint to continue'**
  String get completeCheckpointToContinue;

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
  /// **'COURSE {order} • {title}'**
  String courseLabel(String order, String title);

  /// No description provided for @lessonOf.
  ///
  /// In en, this message translates to:
  /// **'LESSON {order} OF {total}'**
  String lessonOf(int order, int total);

  /// No description provided for @aiTutorLessonContext.
  ///
  /// In en, this message translates to:
  /// **'{course}\nLesson {order} · {lesson}'**
  String aiTutorLessonContext(String course, int order, String lesson);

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

  /// No description provided for @pleaseEnterValidEmailShort.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email.'**
  String get pleaseEnterValidEmailShort;

  /// No description provided for @todayTimestamp.
  ///
  /// In en, this message translates to:
  /// **'TODAY · 09:38'**
  String get todayTimestamp;

  /// No description provided for @aiTutorDefaultLesson.
  ///
  /// In en, this message translates to:
  /// **'IPv4 & subnetting\nLesson 3 — Choosing a subnet mask'**
  String get aiTutorDefaultLesson;

  /// No description provided for @aiTutorSampleCourseQuestion.
  ///
  /// In en, this message translates to:
  /// **'Why does a /26 network have 62 hosts, not 64?'**
  String get aiTutorSampleCourseQuestion;

  /// No description provided for @aiTutorSampleGeneralQuestion.
  ///
  /// In en, this message translates to:
  /// **'What is the difference between a switch and a router?'**
  String get aiTutorSampleGeneralQuestion;

  /// No description provided for @aiTutorSampleCourseAnswer.
  ///
  /// In en, this message translates to:
  /// **'Great question. A /26 prefix leaves 6 host bits. That gives 64 total addresses, but two have special jobs:\n\n1. Network address identifies the subnet.\n2. Broadcast address reaches all hosts.'**
  String get aiTutorSampleCourseAnswer;

  /// No description provided for @aiTutorSampleGeneralAnswer.
  ///
  /// In en, this message translates to:
  /// **'Think of a switch as connecting devices inside the same local network. A router connects different networks, such as your home LAN and the internet.'**
  String get aiTutorSampleGeneralAnswer;

  /// No description provided for @deletionWarning.
  ///
  /// In en, this message translates to:
  /// **'This action cannot be undone.\nYour profile, course progress, quiz history, and all saved notes will be permanently deleted.'**
  String get deletionWarning;

  /// No description provided for @accountDeletionSummary.
  ///
  /// In en, this message translates to:
  /// **'• {courses} completed courses • {lessons} finished lessons\n• All offline packages will be wiped'**
  String accountDeletionSummary(int courses, int lessons);

  /// No description provided for @lpCourse1Title.
  ///
  /// In en, this message translates to:
  /// **'Network foundations'**
  String get lpCourse1Title;

  /// No description provided for @lpCourse2Title.
  ///
  /// In en, this message translates to:
  /// **'OSI & TCP/IP models'**
  String get lpCourse2Title;

  /// No description provided for @lpCourse3Title.
  ///
  /// In en, this message translates to:
  /// **'IPv4 & subnetting'**
  String get lpCourse3Title;

  /// No description provided for @lpCourse4Title.
  ///
  /// In en, this message translates to:
  /// **'Routing essentials'**
  String get lpCourse4Title;

  /// No description provided for @lpCourse5Title.
  ///
  /// In en, this message translates to:
  /// **'Switching & VLANs'**
  String get lpCourse5Title;

  /// No description provided for @lpCourse6Title.
  ///
  /// In en, this message translates to:
  /// **'Network security'**
  String get lpCourse6Title;

  /// No description provided for @lpDetails.
  ///
  /// In en, this message translates to:
  /// **'{lessons} lessons · {minutes} min'**
  String lpDetails(int lessons, int minutes);

  /// No description provided for @lpStatusComplete.
  ///
  /// In en, this message translates to:
  /// **'{percent}% complete · Quiz: {quiz}%'**
  String lpStatusComplete(int percent, int quiz);

  /// No description provided for @lpStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} lessons · {percent}% complete'**
  String lpStatusInProgress(int done, int total, int percent);

  /// No description provided for @lpStatusLocked.
  ///
  /// In en, this message translates to:
  /// **'Pass course {course} with >70% to unlock'**
  String lpStatusLocked(String course);

  /// No description provided for @badgeCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get badgeCompleted;

  /// No description provided for @badgeInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get badgeInProgress;

  /// No description provided for @badgeLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get badgeLocked;

  /// No description provided for @lpNextLesson.
  ///
  /// In en, this message translates to:
  /// **'Next: Lesson 3 - Choosing a subnet mask'**
  String get lpNextLesson;

  /// No description provided for @strongerFoundation.
  ///
  /// In en, this message translates to:
  /// **'A stronger foundation'**
  String get strongerFoundation;

  /// No description provided for @lessonsAndMinutes.
  ///
  /// In en, this message translates to:
  /// **'{lessons} lessons · {minutes} min'**
  String lessonsAndMinutes(int lessons, int minutes);

  /// No description provided for @navPlaceholderLearn.
  ///
  /// In en, this message translates to:
  /// **'Learning Path / Learn Screen'**
  String get navPlaceholderLearn;

  /// No description provided for @navPlaceholderAiTutor.
  ///
  /// In en, this message translates to:
  /// **'AI Tutor Screen'**
  String get navPlaceholderAiTutor;

  /// No description provided for @navPlaceholderProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile Screen'**
  String get navPlaceholderProfile;

  /// No description provided for @settingValueLanguage.
  ///
  /// In en, this message translates to:
  /// **'English · En-us (US)'**
  String get settingValueLanguage;

  /// No description provided for @settingValueAppearance.
  ///
  /// In en, this message translates to:
  /// **'Dark · More immersive'**
  String get settingValueAppearance;

  /// No description provided for @settingValueCurriculum.
  ///
  /// In en, this message translates to:
  /// **'On · Default 1920'**
  String get settingValueCurriculum;

  /// No description provided for @settingValueOffline.
  ///
  /// In en, this message translates to:
  /// **'Secure EN · 1754 MB'**
  String get settingValueOffline;

  /// No description provided for @settingValuePasswordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated 5 months ago'**
  String get settingValuePasswordUpdated;

  /// No description provided for @settingValueEncryption.
  ///
  /// In en, this message translates to:
  /// **'TLS 1.3 · AES-256 secure'**
  String get settingValueEncryption;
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
