// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get yourNetworkingLearningSpace => 'مساحتك لتعلم الشبكات';

  @override
  String get networkingFundamentals => 'أساسيات الشبكات';

  @override
  String get learnPracticeConnect => 'تعلم · تدرّب · تواصل';

  @override
  String get understandNetworkBuildFuture => 'افهم الشبكة.\nابنِ مستقبلك.';

  @override
  String get sixConnectedCourses =>
      'ست دورات متصلة. أدوات عملية. مدرّب ذكي يساعد المفاهيم على التماسك.';

  @override
  String get lanToWan => 'من LAN إلى WAN';

  @override
  String get laptop => 'حاسوب';

  @override
  String get switchLabel => 'مبدّل';

  @override
  String get router => 'موجّه';

  @override
  String get ipRange => '192.168.10.0/24 → 192.168.20.0/24';

  @override
  String get routerForwardsPackets => 'الموجّه يُوجّه الحزم بين الشبكات.';

  @override
  String get signInToContinue => 'سجّل الدخول للمتابعة';

  @override
  String get createFreeAccount => 'أنشئ حساباً مجانياً';

  @override
  String get exploreAsGuest => 'استكشف كضيف';

  @override
  String get termsPrivacy => 'بالمتابعة، أنت توافق على الشروط وسياسة الخصوصية.';

  @override
  String get networkingFundamentalsUpper => 'أساسيات الشبكات';

  @override
  String get welcomeBack => 'مرحباً بعودتك';

  @override
  String get pickUpWhereLeftOff => 'تابع من حيث توقفت.';

  @override
  String get signInTab => 'تسجيل الدخول';

  @override
  String get createAccountTab => 'إنشاء حساب';

  @override
  String get emailAddress => 'عنوان البريد الإلكتروني';

  @override
  String get emailHint => 'sara.ahmed@example.com';

  @override
  String get password => 'كلمة المرور';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get signInSecurely => 'تسجيل دخول آمن';

  @override
  String get encryptedConnection => 'اتصال مشفّر. كلمة مرورك تبقى خاصة.';

  @override
  String get orKeepExploring => 'أو واصل الاستكشاف';

  @override
  String get continueAsGuest => 'المتابعة كضيف';

  @override
  String get newToNetworking => 'جديد في الشبكات؟';

  @override
  String get createAccountToSaveProgress =>
      'أنشئ حساباً لحفظ التقدم وفتح الاختبارات.';

  @override
  String get enterEmail => 'الرجاء إدخال بريدك الإلكتروني.';

  @override
  String get enterValidEmail => 'الرجاء إدخال بريد إلكتروني صالح.';

  @override
  String get enterPassword => 'الرجاء إدخال كلمة المرور.';

  @override
  String get incorrectEmailOrPassword =>
      'بريد إلكتروني أو كلمة مرور غير صحيحة.';

  @override
  String get validEmailRequired => 'الرجاء إدخال عنوان بريد إلكتروني صالح.';

  @override
  String get accountDisabled => 'تم تعطيل هذا الحساب.';

  @override
  String get tooManyAttempts => 'محاولات كثيرة. حاول لاحقاً.';

  @override
  String get cannotConnectEmulator => 'تعذّر الاتصال بمحاكي Firebase.';

  @override
  String get signInFailed => 'فشل تسجيل الدخول.';

  @override
  String profileSyncWarning(String message) {
    return 'تم تسجيل الدخول، لكن لم تتم مزامنة ملفك. $message';
  }

  @override
  String profileSyncStillFailing(String message) {
    return 'مزامنة الملف لا تزال تفشل. $message';
  }

  @override
  String unexpectedError(String error) {
    return 'خطأ غير متوقع: $error';
  }

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get signOutSession => 'إنهاء الجلسة';

  @override
  String get signOutSecurely => 'تسجيل خروج آمن';

  @override
  String get leaveDeviceSafely => 'مغادرة هذا الجهاز بأمان؟';

  @override
  String signingOutAccount(String name) {
    return 'أنت تسجل خروج حساب $name.';
  }

  @override
  String get sessionTokenRemoved =>
      'سيتم إزالة رمز الجلسة والمحادثات المخزنة مؤقتاً من هذا الجهاز. سجلك محفوظ في حسابك السحابي.';

  @override
  String get everythingSecure =>
      'كل شيء آمن.\nستتم معالجة جميع المزامنات المعلقة بأمان عند تسجيل الدخول التالي.';

  @override
  String get confirmSignOut => 'تأكيد تسجيل الخروج';

  @override
  String get staySignedIn => 'البقاء مسجّلاً';

  @override
  String get signOutFailed => 'فشل تسجيل الخروج. حاول مرة أخرى.';

  @override
  String get permanentAccountShutdown => 'إيقاف الحساب نهائياً';

  @override
  String get deleteYourAccount => 'حذف حسابك؟';

  @override
  String get deletionIrreversible =>
      'لا يمكن التراجع عن هذا الإجراء.\nسيتم حذف ملفك، تقدمك، سجل الاختبارات، وجميع الملاحظات المحفوظة نهائياً.';

  @override
  String get accountToBeDeleted => 'الحساب المراد حذفه';

  @override
  String get confirmYourPassword => 'تأكيد كلمة المرور';

  @override
  String get enterAccountPassword => 'أدخل كلمة مرور حسابك';

  @override
  String get typeDeleteToConfirm => 'اكتب DELETE للتأكيد';

  @override
  String get typeDelete => 'DELETE';

  @override
  String get understandPermanent =>
      'أتفهم أن جميع بيانات تعلمي ستُدمَّر نهائياً.';

  @override
  String get deletingAccount => 'جارٍ حذف الحساب…';

  @override
  String get permanentlyDeleteAccount => 'حذف الحساب نهائياً';

  @override
  String get keepMyAccount => 'الاحتفاظ بحسابي';

  @override
  String get enterPasswordToContinue => 'أدخل كلمة المرور للمتابعة.';

  @override
  String get typeDeleteToConfirmError => 'اكتب DELETE للتأكيد.';

  @override
  String get pleaseConfirmPermanent => 'الرجاء تأكيد أنك تفهم أن هذا دائم.';

  @override
  String get noSignedInAccount => 'لا يوجد حساب مسجّل لحذفه.';

  @override
  String get accountAlreadyDeleted => 'تم حذف هذا الحساب بالفعل.';

  @override
  String get accountDeleted => 'تم حذف حسابك.';

  @override
  String deletionTemporarilyUnavailable(String message) {
    return 'الحذف غير متاح مؤقتاً. $message حاول مرة أخرى.';
  }

  @override
  String get passwordIncorrect => 'كلمة المرور غير صحيحة.';

  @override
  String get accountNoLongerMatches =>
      'هذا الحساب لم يعد يطابق المستخدم المسجّل.';

  @override
  String get signInAgainBeforeDelete =>
      'الرجاء تسجيل الدخول مرة أخرى قبل حذف حسابك.';

  @override
  String get reauthenticationFailed => 'فشل إعادة المصادقة.';

  @override
  String get yourLearningIdentity => 'هويتك التعليمية';

  @override
  String get yourLearningIdentityTitle => 'هويتك التعليمية';

  @override
  String get verifiedAccount => 'حساب موثّق';

  @override
  String completedCourses(int completed, int total) {
    return '$completed / $total مكتملة';
  }

  @override
  String lessonsFinished(int count) {
    return '$count دروس منتهية';
  }

  @override
  String get learningPreferences => 'تفضيلات التعلم';

  @override
  String get appLanguage => 'لغة التطبيق';

  @override
  String get appearance => 'المظهر';

  @override
  String get learningCurriculum => 'المنهج';

  @override
  String get offlineDirectories => 'الدلائل غير المتصلة';

  @override
  String get accountAndSecurity => 'الحساب والأمان';

  @override
  String get changePassword => 'تغيير كلمة المرور';

  @override
  String get privacyAndData => 'الخصوصية والبيانات';

  @override
  String lastUpdated(int months) {
    return 'آخر تحديث قبل $months أشهر';
  }

  @override
  String progressSecured(String time) {
    return 'تقدمك آمن.\nآخر مزامنة: اليوم في $time.';
  }

  @override
  String get deleteAccount => 'حذف الحساب';

  @override
  String get guestMode => 'وضع الضيف';

  @override
  String get exploreTheFoundations => 'استكشف الأساسيات';

  @override
  String get guestAccess => 'وصول الضيف';

  @override
  String get previewTodayLearningPathLife =>
      'معاينة اليوم.\nمسار تعلم مدى الحياة.';

  @override
  String get upgradeToFreeAccount =>
      'رقّ حسابك مجاناً للحصول على جميع الدورات الست، التقدم المحفوظ، الاختبارات، ومدرّبك الذكي.';

  @override
  String get sixStepsStrongerFoundation => 'ست خطوات لأساس أقوى';

  @override
  String get noCoursesPublished => 'لم تُنشر أي دورات بعد.';

  @override
  String get openNow => 'مفتوح الآن';

  @override
  String get finishPreviousToUnlock => 'أكمل الدورة السابقة للفتح';

  @override
  String get createAccountToUnlock => 'أنشئ حساباً للفتح';

  @override
  String get openBadge => 'مفتوح';

  @override
  String get lockedBadge => 'مقفل';

  @override
  String get welcomeBackSara => 'مرحباً بعودتك، سارة';

  @override
  String get yourLearningPath => 'مسار تعلمك';

  @override
  String get continueLearning => 'متابعة التعلم';

  @override
  String get resumeLesson => 'استئناف الدرس';

  @override
  String get navLearn => 'تعلم';

  @override
  String get navTools => 'أدوات';

  @override
  String get navAiTutor => 'المدرّب';

  @override
  String get navProfile => 'الملف';

  @override
  String get explainItConnectItUnderstandIt => 'اشرحها. اربطها. افهمها.';

  @override
  String get yourNetworkingTutor => 'مدرّبك في الشبكات';

  @override
  String get thisCourse => 'هذه الدورة';

  @override
  String get generalChat => 'محادثة عامة';

  @override
  String get courseContextAttached => 'سياق الدورة مُرفق';

  @override
  String get freshNetworkingConversation =>
      'محادثة شبكات جديدة. لا يوجد سياق درس مُرفق. اسأل عن أي مفهوم شبكات.';

  @override
  String get networkingTutor => 'مدرّب الشبكات';

  @override
  String get askNetworkingQuestion => 'اسأل سؤالاً عن الشبكات...';

  @override
  String get focusModeIsOn => 'وضع التركيز مفعّل';

  @override
  String get assessmentActiveChatsPaused =>
      'اختبارك نشط. تم إيقاف المحادثات العامة والخاصة بالدورة للحفاظ على عدالة كل محاولة.';

  @override
  String get tutorUnavailableDuringQuizzes =>
      'المدرّب غير متاح أثناء الاختبارات النشطة';

  @override
  String get canChatAfterQuizSubmitted =>
      'يمكنك المحادثة مرة أخرى بعد تسليم اختبارك أو انتهاء المؤقت. تبديل اللغة لن يرفع هذا القيد.';

  @override
  String get ipv4AssessmentActive => 'اختبار IPv4 نشط';

  @override
  String get returnToMyQuiz => 'العودة إلى اختباري';

  @override
  String get tutorPausedDuringQuiz => 'المدرّب متوقف أثناء اختبارك';

  @override
  String get offlineNetworkToolkit => 'مجموعة أدوات الشبكة غير المتصلة';

  @override
  String get subnetCalculator => 'حاسبة الشبكات الفرعية';

  @override
  String get offlineOnDevice => '100% غير متصل • على الجهاز';

  @override
  String get calculateIpv4Subnet =>
      'احسب شبكة IPv4 فرعية، افحص القيم الثنائية، وخطط شبكات غير متساوية باستخدام VLSM.';

  @override
  String get ipv4Subnet => 'Subnet IPv4';

  @override
  String get ipv4Address => 'عنوان IPv4';

  @override
  String get prefixLengthCidr => 'طول البادئة / CIDR';

  @override
  String get calculateSubnet => 'احسب Subnet';

  @override
  String get eachOctetMustBeNumber => 'يجب أن يكون كل بايت رقماً من 0 إلى 255.';

  @override
  String get usePrefixBetween => 'استخدم بادئة بين /0 و /32.';

  @override
  String get noResultsGenerated =>
      'لم يتم إنشاء نتائج. صحح عنوان IP والبادئة. النتائج السابقة مخفية لتجنب استخدام قيم غير صالحة.';

  @override
  String get subnetResults => 'نتائج Subnet';

  @override
  String get copyAll => 'نسخ الكل';

  @override
  String get networkAddress => 'عنوان الشبكة';

  @override
  String get subnetMaskLabel => 'قناع Subnet';

  @override
  String get usableHostRange => 'نطاق المضيفين الصالحين';

  @override
  String get broadcastAddress => 'عنوان البث';

  @override
  String addressesCount(int count) {
    return '• $count عنوان';
  }

  @override
  String usableHostsCount(int count) {
    return '• $count مضيف صالح';
  }

  @override
  String get binaryConversion => 'تحويل binary';

  @override
  String get ipAddress4x8bits => 'عنوان IP · 4 × 8 bits';

  @override
  String get subnetMaskNetworkBits => 'قناع Subnet · bits الشبكة';

  @override
  String get freeAccount => 'حساب مجاني';

  @override
  String get fullName => 'الاسم الكامل';

  @override
  String get phoneNumber => 'رقم الهاتف';

  @override
  String get locationCountry => 'الموقع / الدولة';

  @override
  String get confirmPassword => 'تأكيد كلمة المرور';

  @override
  String get createMyAccount => 'إنشاء حسابي';

  @override
  String get startYourLearningPath => 'ابدأ مسار تعلمك';

  @override
  String get iAgreeTerms => 'أوافق على شروط الخدمة وسياسة الخصوصية.';

  @override
  String get accountCreatedSuccessfully => 'تم إنشاء الحساب بنجاح.';

  @override
  String get accountCreatedProfileNotSynced =>
      'تم إنشاء الحساب، لكن لم تتم مزامنة ملفك. ';

  @override
  String get accountCreationFailed => 'فشل إنشاء الحساب.';

  @override
  String get passwordTooWeak => 'كلمة المرور ضعيفة جداً.';

  @override
  String get passwordMustBe8 => 'كلمة المرور يجب أن تكون 8 أحرف على الأقل.';

  @override
  String get passwordsDoNotMatch => 'كلمتا المرور غير متطابقتين.';

  @override
  String get pleaseConfirmPassword => 'الرجاء تأكيد كلمة المرور.';

  @override
  String get pleaseEnterPassword => 'الرجاء إدخال كلمة مرور.';

  @override
  String get pleaseEnterValidEmail => 'الرجاء إدخال عنوان بريد إلكتروني صالح.';

  @override
  String get thisEmailAlreadyRegistered => 'هذا البريد الإلكتروني مسجل بالفعل.';

  @override
  String get useAtLeast8Chars =>
      'استخدم 8 أحرف على الأقل، مع أحرف كبيرة وصغيرة، رقم ورمز.';

  @override
  String get strongPassword => '12 حرفاً · كلمة مرور قوية';

  @override
  String get phoneHint => '+20 1012345678';

  @override
  String get locationHint => 'القاهرة، مصر';

  @override
  String get passwordHint => '••••••••••••';

  @override
  String get pleaseEnterFullName => 'الرجاء إدخال اسمك الكامل.';

  @override
  String get courseAllLessonsComplete => 'الدورة 03 · جميع الدروس الـ 5 مكتملة';

  @override
  String get ipv4Assessment => 'تقييم IPv4';

  @override
  String get questionLabel => 'سؤال';

  @override
  String get serverSyncedJustNow => 'مزامن مع الخادم · الآن';

  @override
  String get timeLimitAutoSubmit =>
      'الحد الزمني: 15 دقيقة · إرسال تلقائي عند 00:00';

  @override
  String get multipleChoice => 'اختيار متعدد';

  @override
  String get notSavedYet => 'لم يُحفظ بعد';

  @override
  String get selectOneAnswer => 'اختر إجابة واحدة · نقطة واحدة';

  @override
  String get savingLatestAnswer => 'جارٍ حفظ إجابتك الأخيرة...';

  @override
  String answersSavedProgress(int saved, int total) {
    return '$saved من $total إجابات محفوظة. ابقَ في هذه الشاشة حتى تكتمل المزامنة.';
  }

  @override
  String get legendSavedCurrentUnanswered =>
      'أخضر: محفوظ · أزرق: الحالي · الحدود: غير مُجابة';

  @override
  String get nextQuestion => 'السؤال التالي';

  @override
  String get goToSubmission => 'الانتقال إلى التسليم';

  @override
  String get previousQuestion => 'السؤال السابق';

  @override
  String get aiTutorUnavailableDuringQuiz =>
      'المدرّب والأدوات التعليمية غير متاحة أثناء هذا الاختبار.';

  @override
  String get ipv4AssessmentEvaluation => 'تقييم IPv4 · التقييم';

  @override
  String correctUnlocked(int correct, int percent) {
    return '$correct صحيحة • فُتح $percent%';
  }

  @override
  String incorrectUnansweredCompleted(
    int incorrect,
    int unanswered,
    int completed,
    int total,
  ) {
    return '$incorrect خاطئة • $unanswered غير مُجابة • $completed من $total مكتملة';
  }

  @override
  String get unlockedRoutingEssentials => 'لقد فتحت Routing essentials!';

  @override
  String get metPassingThreshold =>
      'لقد حققت الحد الأدنى للنجاح 70% للانتقال إلى الدورة التالية.';

  @override
  String get startRoutingEssentials => 'بدء Routing essentials';

  @override
  String get reviewEveryAnswer => 'مراجعة كل إجابة';

  @override
  String get tenQuestions => '10 أسئلة';

  @override
  String get breakdownOfAnswers =>
      'هذا تفصيل لجميع الإجابات الـ 10. انتبه جيداً لأي إجابات خاطئة.';

  @override
  String get returnToLearningPath => 'العودة إلى مسار التعلم';

  @override
  String get yourAnswer => 'إجابتك:';

  @override
  String get correctAnswer => 'الإجابة الصحيحة:';

  @override
  String get allAnswersSaved => 'تم حفظ جميع الإجابات الـ 10';

  @override
  String get continueReviewing => 'متابعة المراجعة';

  @override
  String get lastSyncedSafe => 'آخر مزامنة في 09:41:12. يمكنك التسليم بأمان.';

  @override
  String get readyToSubmitAnswers => 'جاهز لتسليم 10 إجابات؟';

  @override
  String get submitQuiz => 'تسليم الاختبار';

  @override
  String get attemptFinalScoreUnlocks =>
      'ستكون محاولتك نهائية. نتيجة 70% أو أعلى تفتح Routing essentials.';

  @override
  String moduleDetails(String order) {
    return 'تفاصيل الوحدة $order';
  }

  @override
  String get courseContent => 'محتوى الدورة';

  @override
  String get lessonsInThisModule => 'الدروس في هذه الوحدة';

  @override
  String get noPublishedLessons => 'هذه الدورة ليس لها دروس منشورة بعد.';

  @override
  String minRead(int minutes) {
    return '$minutes دقيقة قراءة';
  }

  @override
  String get accessRestricted => 'وصول مقيد';

  @override
  String get answerCorrectlyToComplete =>
      'أجب بشكل صحيح لإكمال هذا الدرس. محاولات غير محدودة.';

  @override
  String get askAiTutorAboutLesson => 'اسأل المدرّب الذكي عن هذا الدرس';

  @override
  String get cancel => 'إلغاء';

  @override
  String get checkAnswer => 'تحقق من الإجابة';

  @override
  String get completeCheckpointToContinue => 'أكمل نقطة التحقق للمتابعة';

  @override
  String get guestsCannotTakeAssessments =>
      'الضيوف لا يمكنهم إجراء التقييمات أو الاختبارات.';

  @override
  String get logIn => 'تسجيل الدخول';

  @override
  String get pleaseLogInOrCreateAccount =>
      'الرجاء تسجيل الدخول أو إنشاء حساب للوصول إلى الامتحانات.';

  @override
  String get requiredCheckpoint => 'نقطة تحقق مطلوبة';

  @override
  String get lessonCouldNotBeLoaded => 'تعذّر تحميل هذا الدرس.';

  @override
  String get noPublishedContent => 'هذا الدرس ليس له محتوى منشور بعد.';

  @override
  String get videoLesson => 'درس فيديو';

  @override
  String courseLabel(String order, String title) {
    return 'الدورة $order • $title';
  }

  @override
  String lessonOf(int order, int total) {
    return 'الدرس $order من $total';
  }

  @override
  String aiTutorLessonContext(String course, int order, String lesson) {
    return '$course\nالدرس $order · $lesson';
  }

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get createAccount => 'إنشاء حساب';

  @override
  String get pleaseEnterValidEmailShort => 'الرجاء إدخال بريد إلكتروني صالح.';

  @override
  String get todayTimestamp => 'اليوم · 09:38';

  @override
  String get aiTutorDefaultLesson =>
      'IPv4 والشبكات الفرعية\nالدرس 3 — اختيار قناع الشبكة الفرعية';

  @override
  String get aiTutorSampleCourseQuestion =>
      'لماذا تحتوي شبكة /26 على 62 مضيفاً وليس 64؟';

  @override
  String get aiTutorSampleGeneralQuestion =>
      'ما الفرق بين المبدّل (switch) والموجّه (router)؟';

  @override
  String get aiTutorSampleCourseAnswer =>
      'سؤال رائع. البادئة /26 تترك 6 بتات للمضيف. هذا يعطي 64 عنواناً إجمالياً، لكن اثنين لهما وظائف خاصة:\n\n1. عنوان الشبكة يحدد الشبكة الفرعية.\n2. عنوان البث يصل إلى جميع المضيفين.';

  @override
  String get aiTutorSampleGeneralAnswer =>
      'تخيل المبدّل كجهاز يربط الأجهزة داخل نفس الشبكة المحلية. أما الموجّه فيربط شبكات مختلفة، مثل شبكتك المحلية والإنترنت.';

  @override
  String get deletionWarning =>
      'لا يمكن التراجع عن هذا الإجراء.\nسيتم حذف ملفك، تقدمك، سجل الاختبارات، وجميع الملاحظات المحفوظة نهائياً.';

  @override
  String accountDeletionSummary(int courses, int lessons) {
    return '• $courses دورات مكتملة • $lessons درساً منتهياً\n• سيتم محو جميع الحزم غير المتصلة';
  }

  @override
  String get lpCourse1Title => 'أساسيات الشبكات';

  @override
  String get lpCourse2Title => 'نماذج OSI و TCP/IP';

  @override
  String get lpCourse3Title => 'IPv4 والشبكات الفرعية';

  @override
  String get lpCourse4Title => 'أساسيات التوجيه';

  @override
  String get lpCourse5Title => 'التبديل وشبكات VLAN';

  @override
  String get lpCourse6Title => 'أمان الشبكات';

  @override
  String lpDetails(int lessons, int minutes) {
    return '$lessons درساً · $minutes دقيقة';
  }

  @override
  String lpStatusComplete(int percent, int quiz) {
    return 'مكتمل بنسبة $percent% · الاختبار: $quiz%';
  }

  @override
  String lpStatusInProgress(int done, int total, int percent) {
    return '$done من $total دروس · مكتمل بنسبة $percent%';
  }

  @override
  String lpStatusLocked(String course) {
    return 'اجتز الدورة $course بنسبة >70% لفتحها';
  }

  @override
  String get badgeCompleted => 'مكتمل';

  @override
  String get badgeInProgress => 'قيد التقدم';

  @override
  String get badgeLocked => 'مغلق';

  @override
  String get lpNextLesson => 'التالي: الدرس 3 - اختيار قناع الشبكة الفرعية';

  @override
  String get strongerFoundation => 'أساس أقوى';

  @override
  String lessonsAndMinutes(int lessons, int minutes) {
    return '$lessons درساً · $minutes دقيقة';
  }

  @override
  String get navPlaceholderLearn => 'مسار التعلم / شاشة التعلم';

  @override
  String get navPlaceholderAiTutor => 'شاشة المدرب الذكي';

  @override
  String get navPlaceholderProfile => 'شاشة الملف الشخصي';

  @override
  String get settingValueLanguage => 'الإنجليزية · إن-يو-إس (US)';

  @override
  String get settingValueAppearance => 'داكن · أكثر غمراً';

  @override
  String get settingValueCurriculum => 'مفعّل · الوضع الافتراضي 1920';

  @override
  String get settingValueOffline => 'آمن EN · 1754 ميغابايت';

  @override
  String get settingValuePasswordUpdated => 'آخر تحديث قبل 5 أشهر';

  @override
  String get settingValueEncryption => 'TLS 1.3 · AES-256 آمن';
}
