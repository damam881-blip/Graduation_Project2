// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get yourNetworkingLearningSpace => 'YOUR NETWORKING LEARNING SPACE';

  @override
  String get networkingFundamentals => 'Networking Fundamentals';

  @override
  String get learnPracticeConnect => 'LEARN Â· PRACTICE Â· CONNECT';

  @override
  String get understandNetworkBuildFuture =>
      'Understand the network.\nBuild your future.';

  @override
  String get sixConnectedCourses =>
      'Six connected courses. Hands-on tools. An AI tutor that helps the concepts click.';

  @override
  String get lanToWan => 'LAN TO WAN';

  @override
  String get laptop => 'Laptop';

  @override
  String get switchLabel => 'Switch';

  @override
  String get router => 'Router';

  @override
  String get ipRange => '192.168.10.0/24 â†’ 192.168.20.0/24';

  @override
  String get routerForwardsPackets =>
      'A router forwards packets between networks.';

  @override
  String get signInToContinue => 'Sign in to continue';

  @override
  String get createFreeAccount => 'Create a free account';

  @override
  String get exploreAsGuest => 'Explore as a guest';

  @override
  String get termsPrivacy =>
      'By continuing, you agree to our Terms and Privacy Policy.';

  @override
  String get networkingFundamentalsUpper => 'NETWORKING FUNDAMENTALS';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String get pickUpWhereLeftOff => 'Pick up where your learning left off.';

  @override
  String get signInTab => 'Sign in';

  @override
  String get createAccountTab => 'Create account';

  @override
  String get emailAddress => 'Email address';

  @override
  String get emailHint => 'sara.ahmed@example.com';

  @override
  String get password => 'Password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get signInSecurely => 'Sign in securely';

  @override
  String get encryptedConnection =>
      'Encrypted connection. Your password stays private.';

  @override
  String get orKeepExploring => 'OR KEEP EXPLORING';

  @override
  String get continueAsGuest => 'Continue as guest';

  @override
  String get newToNetworking => 'New to networking?';

  @override
  String get createAccountToSaveProgress =>
      'Create an account to save progress and unlock quizzes.';

  @override
  String get enterEmail => 'Please enter your email.';

  @override
  String get enterValidEmail => 'Please enter a valid email.';

  @override
  String get enterPassword => 'Please enter your password.';

  @override
  String get incorrectEmailOrPassword => 'Incorrect email or password.';

  @override
  String get validEmailRequired => 'Please enter a valid email address.';

  @override
  String get accountDisabled => 'This account has been disabled.';

  @override
  String get tooManyAttempts => 'Too many attempts. Please try again later.';

  @override
  String get cannotConnectEmulator =>
      'Cannot connect to the Firebase Emulator.';

  @override
  String get signInFailed => 'Sign-in failed.';

  @override
  String profileSyncWarning(String message) {
    return 'Signed in, but your profile was not synced. $message';
  }

  @override
  String profileSyncStillFailing(String message) {
    return 'Profile sync still failing. $message';
  }

  @override
  String unexpectedError(String error) {
    return 'Unexpected error: $error';
  }

  @override
  String get retry => 'Retry';

  @override
  String get signOutSession => 'SIGN OUT SESSION';

  @override
  String get signOutSecurely => 'Sign out securely';

  @override
  String get leaveDeviceSafely => 'Leave this device safely?';

  @override
  String signingOutAccount(String name) {
    return 'You\'re signing out of $name\'s account.';
  }

  @override
  String get sessionTokenRemoved =>
      'The session token and private cached chats will be removed from this device. Your record is kept safe in our cloud account.';

  @override
  String get everythingSecure =>
      'Everything is secure.\nAll pending syncs will be safely processed on next login.';

  @override
  String get confirmSignOut => 'Confirm sign out';

  @override
  String get staySignedIn => 'Stay signed in';

  @override
  String get signOutFailed => 'Sign out failed. Please try again.';

  @override
  String get permanentAccountShutdown => 'PERMANENT ACCOUNT SHUTDOWN';

  @override
  String get deleteYourAccount => 'Delete your account?';

  @override
  String get deletionIrreversible =>
      'This action cannot be undone.\nYour profile, course progress, quiz history, and all saved notes will be permanently deleted.';

  @override
  String get accountToBeDeleted => 'Account to be deleted';

  @override
  String get confirmYourPassword => 'Confirm your password';

  @override
  String get enterAccountPassword => 'Enter your account password';

  @override
  String get typeDeleteToConfirm => 'Type DELETE to confirm';

  @override
  String get typeDelete => 'DELETE';

  @override
  String get understandPermanent =>
      'I understand that all my learning data will be permanently destroyed.';

  @override
  String get deletingAccount => 'Deleting account...';

  @override
  String get permanentlyDeleteAccount => 'Permanently delete account';

  @override
  String get keepMyAccount => 'Keep my account';

  @override
  String get enterPasswordToContinue => 'Enter your password to continue.';

  @override
  String get typeDeleteToConfirmError => 'Type DELETE to confirm.';

  @override
  String get pleaseConfirmPermanent =>
      'Please confirm that you understand this is permanent.';

  @override
  String get noSignedInAccount => 'No signed-in account to delete.';

  @override
  String get accountAlreadyDeleted => 'This account was already deleted.';

  @override
  String get accountDeleted => 'Your account has been deleted.';

  @override
  String deletionTemporarilyUnavailable(String message) {
    return 'Deletion is temporarily unavailable. $message Please try again.';
  }

  @override
  String get passwordIncorrect => 'The password is incorrect.';

  @override
  String get accountNoLongerMatches =>
      'This account no longer matches the signed-in user.';

  @override
  String get signInAgainBeforeDelete =>
      'Please sign in again before deleting your account.';

  @override
  String get reauthenticationFailed => 'Re-authentication failed.';

  @override
  String get yourLearningIdentity => 'YOUR LEARNING IDENTITY';

  @override
  String get yourLearningIdentityTitle => 'Your learning identity';

  @override
  String get verifiedAccount => 'Verified account';

  @override
  String completedCourses(int completed, int total) {
    return '$completed / $total completed';
  }

  @override
  String lessonsFinished(int count) {
    return '$count lessons finished';
  }

  @override
  String get learningPreferences => 'Learning preferences';

  @override
  String get appLanguage => 'App language';

  @override
  String get appearance => 'Appearance';

  @override
  String get learningCurriculum => 'Learning curriculum';

  @override
  String get offlineDirectories => 'Offline directories';

  @override
  String get accountAndSecurity => 'Account & security';

  @override
  String get changePassword => 'Change password';

  @override
  String get privacyAndData => 'Privacy & data';

  @override
  String lastUpdated(int months) {
    return 'Last updated $months months ago';
  }

  @override
  String progressSecured(String time) {
    return 'Your progress is secured.\nLast synced: Today at $time.';
  }

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get guestMode => 'GUEST MODE';

  @override
  String get exploreTheFoundations => 'Explore the foundations';

  @override
  String get guestAccess => 'GUEST ACCESS';

  @override
  String get previewTodayLearningPathLife =>
      'A preview today.\nA learning path for life.';

  @override
  String get upgradeToFreeAccount =>
      'Upgrade to a free account for all 6 courses, saved progress, quizzes and your AI tutor.';

  @override
  String get sixStepsStrongerFoundation => 'Six steps to a stronger foundation';

  @override
  String get noCoursesPublished => 'No courses are published yet.';

  @override
  String get openNow => 'Open now';

  @override
  String get finishPreviousToUnlock => 'Finish the previous course to unlock';

  @override
  String get createAccountToUnlock => 'Create an account to unlock';

  @override
  String get openBadge => 'Open';

  @override
  String get lockedBadge => 'Locked';

  @override
  String get welcomeBackSara => 'WELCOME BACK, SARA';

  @override
  String get yourLearningPath => 'Your learning path';

  @override
  String get continueLearning => 'CONTINUE LEARNING';

  @override
  String get resumeLesson => 'Resume lesson';

  @override
  String get navLearn => 'Learn';

  @override
  String get navTools => 'Tools';

  @override
  String get navAiTutor => 'AI Tutor';

  @override
  String get navProfile => 'Profile';

  @override
  String get explainItConnectItUnderstandIt =>
      'EXPLAIN IT. CONNECT IT. UNDERSTAND IT.';

  @override
  String get yourNetworkingTutor => 'Your networking tutor';

  @override
  String get thisCourse => 'This course';

  @override
  String get generalChat => 'General chat';

  @override
  String get courseContextAttached => 'COURSE CONTEXT ATTACHED';

  @override
  String get freshNetworkingConversation =>
      'A fresh networking conversation. No lesson context attached. Ask about any networking concept.';

  @override
  String get networkingTutor => 'NETWORKING TUTOR';

  @override
  String get askNetworkingQuestion => 'Ask a networking question...';

  @override
  String get focusModeIsOn => 'Focus mode is on';

  @override
  String get assessmentActiveChatsPaused =>
      'Your assessment is active. General and course chats are paused to keep every attempt fair.';

  @override
  String get tutorUnavailableDuringQuizzes =>
      'Tutor unavailable during active quizzes';

  @override
  String get canChatAfterQuizSubmitted =>
      'You can chat again after your quiz is submitted or the timer expires. Switching languages will not remove this restriction.';

  @override
  String get ipv4AssessmentActive => 'IPv4 assessment active';

  @override
  String get returnToMyQuiz => 'Return to my quiz';

  @override
  String get tutorPausedDuringQuiz => 'Tutor paused during your quiz';

  @override
  String get offlineNetworkToolkit => 'YOUR OFFLINE NETWORK TOOLKIT';

  @override
  String get subnetCalculator => 'Subnet calculator';

  @override
  String get offlineOnDevice => '100% OFFLINE • ON DEVICE';

  @override
  String get calculateIpv4Subnet =>
      'Calculate an IPv4 subnet, inspect binary values, and plan unequal networks with VLSM.';

  @override
  String get ipv4Subnet => 'IPv4 subnet';

  @override
  String get ipv4Address => 'IPv4 address';

  @override
  String get prefixLengthCidr => 'Prefix length / CIDR';

  @override
  String get calculateSubnet => 'Calculate subnet';

  @override
  String get eachOctetMustBeNumber =>
      'Each octet must be a number from 0 to 255.';

  @override
  String get usePrefixBetween => 'Use a prefix between /0 and /32.';

  @override
  String get noResultsGenerated =>
      'No results generated. Correct the IP address and prefix. Previous results are hidden to avoid using invalid values.';

  @override
  String get subnetResults => 'Subnet results';

  @override
  String get copyAll => 'Copy all';

  @override
  String get networkAddress => 'Network address';

  @override
  String get subnetMaskLabel => 'Subnet mask';

  @override
  String get usableHostRange => 'Usable host range';

  @override
  String get broadcastAddress => 'Broadcast address';

  @override
  String addressesCount(int count) {
    return '• $count addresses';
  }

  @override
  String usableHostsCount(int count) {
    return '• $count usable hosts';
  }

  @override
  String get binaryConversion => 'Binary conversion';

  @override
  String get ipAddress4x8bits => 'IP address · 4 × 8 bits';

  @override
  String get subnetMaskNetworkBits => 'Subnet mask · Network bits';

  @override
  String get freeAccount => 'FREE ACCOUNT';

  @override
  String get fullName => 'Full name';

  @override
  String get phoneNumber => 'Phone number';

  @override
  String get locationCountry => 'Location / Country';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get createMyAccount => 'Create my account';

  @override
  String get startYourLearningPath => 'Start your learning path';

  @override
  String get iAgreeTerms =>
      'I agree to the Terms of Service and Privacy Policy.';

  @override
  String get accountCreatedSuccessfully => 'Account created successfully.';

  @override
  String get accountCreatedProfileNotSynced =>
      'Account created, but your profile was not synced. ';

  @override
  String get accountCreationFailed => 'Account creation failed.';

  @override
  String get passwordTooWeak => 'Password is too weak.';

  @override
  String get passwordMustBe8 => 'Password must be at least 8 characters.';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match.';

  @override
  String get pleaseConfirmPassword => 'Please confirm your password.';

  @override
  String get pleaseEnterPassword => 'Please enter a password.';

  @override
  String get pleaseEnterValidEmail => 'Please enter a valid email address.';

  @override
  String get thisEmailAlreadyRegistered => 'This email is already registered.';

  @override
  String get useAtLeast8Chars =>
      'Use at least 8 characters, with uppercase and lowercase letters, a number and a symbol.';

  @override
  String get strongPassword => '12 characters · Strong password';

  @override
  String get phoneHint => '+20 1012345678';

  @override
  String get locationHint => 'Cairo, Egypt';

  @override
  String get passwordHint => '••••••••••••';

  @override
  String get pleaseEnterFullName => 'Please enter your full name.';

  @override
  String get courseAllLessonsComplete => 'COURSE 03 · ALL 5 LESSONS COMPLETE';

  @override
  String get ipv4Assessment => 'IPv4 assessment';

  @override
  String get questionLabel => 'QUESTION';

  @override
  String get serverSyncedJustNow => 'Server-synced · just now';

  @override
  String get timeLimitAutoSubmit =>
      'Time limit: 15 minutes · Auto-submit at 00:00';

  @override
  String get multipleChoice => 'MULTIPLE CHOICE';

  @override
  String get notSavedYet => 'Not saved yet';

  @override
  String get selectOneAnswer => 'Select one answer · 1 point';

  @override
  String get savingLatestAnswer => 'Saving your latest answer...';

  @override
  String answersSavedProgress(int saved, int total) {
    return '$saved of $total answers saved. Stay on this screen until sync completes.';
  }

  @override
  String get legendSavedCurrentUnanswered =>
      'Green: saved · Blue: current · Outline: unanswered';

  @override
  String get nextQuestion => 'Next question';

  @override
  String get goToSubmission => 'Go to submission';

  @override
  String get previousQuestion => 'Previous question';

  @override
  String get aiTutorUnavailableDuringQuiz =>
      'AI Tutor and learning tools are unavailable during this quiz.';

  @override
  String get ipv4AssessmentEvaluation => 'IPv4 assessment · Evaluation';

  @override
  String correctUnlocked(int correct, int percent) {
    return '$correct correct • Unlocked $percent%';
  }

  @override
  String incorrectUnansweredCompleted(
    int incorrect,
    int unanswered,
    int completed,
    int total,
  ) {
    return '$incorrect incorrect • Unanswered $unanswered • Completed $completed of $total';
  }

  @override
  String get unlockedRoutingEssentials =>
      'You\'ve unlocked Routing essentials!';

  @override
  String get metPassingThreshold =>
      'You\'ve met the 70% minimum passing threshold required to move to the next course.';

  @override
  String get startRoutingEssentials => 'Start Routing essentials';

  @override
  String get reviewEveryAnswer => 'Review every answer';

  @override
  String get tenQuestions => '10 questions';

  @override
  String get breakdownOfAnswers =>
      'This is a breakdown of all 10 answers. Pay close attention to any incorrect answers.';

  @override
  String get returnToLearningPath => 'Return to learning path';

  @override
  String get yourAnswer => 'Your answer:';

  @override
  String get correctAnswer => 'Correct answer:';

  @override
  String get allAnswersSaved => 'All 10 answers are saved';

  @override
  String get continueReviewing => 'Continue reviewing';

  @override
  String get lastSyncedSafe =>
      'Last synced at 09:41:12. You can submit safely.';

  @override
  String get readyToSubmitAnswers => 'Ready to submit 10 answers?';

  @override
  String get submitQuiz => 'Submit quiz';

  @override
  String get attemptFinalScoreUnlocks =>
      'Your attempt will be final. A score of 70% or higher unlocks Routing essentials.';

  @override
  String moduleDetails(String order) {
    return 'MODULE $order DETAILS';
  }

  @override
  String get courseContent => 'Course content';

  @override
  String get lessonsInThisModule => 'Lessons in this Module';

  @override
  String get noPublishedLessons => 'This course has no published lessons yet.';

  @override
  String minRead(int minutes) {
    return '$minutes min read';
  }

  @override
  String get accessRestricted => 'Access Restricted';

  @override
  String get answerCorrectlyToComplete =>
      'Answer correctly to complete this lesson. Unlimited attempts.';

  @override
  String get askAiTutorAboutLesson => 'Ask AI Tutor about this lesson';

  @override
  String get cancel => 'Cancel';

  @override
  String get checkAnswer => 'Check answer';

  @override
  String get completeCheckpointToContinue => 'Complete checkpoint to continue';

  @override
  String get guestsCannotTakeAssessments =>
      'Guests cannot take graded assessments or quizzes.';

  @override
  String get logIn => 'Log In';

  @override
  String get pleaseLogInOrCreateAccount =>
      'Please log in or create a free account to access exams.';

  @override
  String get requiredCheckpoint => 'REQUIRED CHECKPOINT';

  @override
  String get lessonCouldNotBeLoaded => 'This lesson could not be loaded.';

  @override
  String get noPublishedContent => 'This lesson has no published content yet.';

  @override
  String get videoLesson => 'VIDEO LESSON';

  @override
  String courseLabel(String order, String title) {
    return 'COURSE $order • $title';
  }

  @override
  String lessonOf(int order, int total) {
    return 'LESSON $order OF $total';
  }

  @override
  String aiTutorLessonContext(String course, int order, String lesson) {
    return '$course\nLesson $order · $lesson';
  }

  @override
  String get signIn => 'Sign in';

  @override
  String get createAccount => 'Create account';

  @override
  String get pleaseEnterValidEmailShort => 'Please enter a valid email.';

  @override
  String get todayTimestamp => 'TODAY · 09:38';

  @override
  String get aiTutorDefaultLesson =>
      'IPv4 & subnetting\nLesson 3 — Choosing a subnet mask';

  @override
  String get aiTutorSampleCourseQuestion =>
      'Why does a /26 network have 62 hosts, not 64?';

  @override
  String get aiTutorSampleGeneralQuestion =>
      'What is the difference between a switch and a router?';

  @override
  String get aiTutorSampleCourseAnswer =>
      'Great question. A /26 prefix leaves 6 host bits. That gives 64 total addresses, but two have special jobs:\n\n1. Network address identifies the subnet.\n2. Broadcast address reaches all hosts.';

  @override
  String get aiTutorSampleGeneralAnswer =>
      'Think of a switch as connecting devices inside the same local network. A router connects different networks, such as your home LAN and the internet.';

  @override
  String get deletionWarning =>
      'This action cannot be undone.\nYour profile, course progress, quiz history, and all saved notes will be permanently deleted.';

  @override
  String accountDeletionSummary(int courses, int lessons) {
    return '• $courses completed courses • $lessons finished lessons\n• All offline packages will be wiped';
  }

  @override
  String get lpCourse1Title => 'Network foundations';

  @override
  String get lpCourse2Title => 'OSI & TCP/IP models';

  @override
  String get lpCourse3Title => 'IPv4 & subnetting';

  @override
  String get lpCourse4Title => 'Routing essentials';

  @override
  String get lpCourse5Title => 'Switching & VLANs';

  @override
  String get lpCourse6Title => 'Network security';

  @override
  String lpDetails(int lessons, int minutes) {
    return '$lessons lessons · $minutes min';
  }

  @override
  String lpStatusComplete(int percent, int quiz) {
    return '$percent% complete · Quiz: $quiz%';
  }

  @override
  String lpStatusInProgress(int done, int total, int percent) {
    return '$done of $total lessons · $percent% complete';
  }

  @override
  String lpStatusLocked(String course) {
    return 'Pass course $course with >70% to unlock';
  }

  @override
  String get badgeCompleted => 'Completed';

  @override
  String get badgeInProgress => 'In progress';

  @override
  String get badgeLocked => 'Locked';

  @override
  String get lpNextLesson => 'Next: Lesson 3 - Choosing a subnet mask';

  @override
  String get strongerFoundation => 'A stronger foundation';

  @override
  String lessonsAndMinutes(int lessons, int minutes) {
    return '$lessons lessons · $minutes min';
  }

  @override
  String get navPlaceholderLearn => 'Learning Path / Learn Screen';

  @override
  String get navPlaceholderAiTutor => 'AI Tutor Screen';

  @override
  String get navPlaceholderProfile => 'Profile Screen';

  @override
  String get settingValueLanguage => 'English · En-us (US)';

  @override
  String get settingValueAppearance => 'Dark · More immersive';

  @override
  String get settingValueCurriculum => 'On · Default 1920';

  @override
  String get settingValueOffline => 'Secure EN · 1754 MB';

  @override
  String get settingValuePasswordUpdated => 'Last updated 5 months ago';

  @override
  String get settingValueEncryption => 'TLS 1.3 · AES-256 secure';
}
