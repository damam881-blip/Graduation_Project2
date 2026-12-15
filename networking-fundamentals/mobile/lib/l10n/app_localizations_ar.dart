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
  String get learnPracticeConnect => 'تعلّم · تدرّب · تواصل';

  @override
  String get understandNetworkBuildFuture => 'افهم الشبكة.\nابنِ مستقبلك.';

  @override
  String get sixConnectedCourses =>
      'ست دورات متصلة. أدوات عملية. مسار تعلم يمكنك الاستمرار فيه.';

  @override
  String get lanToWan => 'من LAN إلى WAN';

  @override
  String get laptop => 'حاسوب';

  @override
  String get switchLabel => 'مبدّل';

  @override
  String get router => 'موجّه';

  @override
  String get ipRange => '192.168.10.0/24 ← 192.168.20.0/24';

  @override
  String get routerForwardsPackets => 'الموجّه يمرّر الحزم بين الشبكات.';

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
  String get emailHint => 'you@example.com';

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
      'أنشئ حساباً ليُحفظ ملفك ويتزامن بين أجهزتك.';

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
  String get unexpectedErrorMessage => 'خطأ غير متوقع.';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get save => 'حفظ';

  @override
  String get saved => 'تم الحفظ.';

  @override
  String saveFailed(String message) {
    return 'تعذّر الحفظ. $message';
  }

  @override
  String get cancel => 'إلغاء';

  @override
  String get learnerLabel => 'متعلّم';

  @override
  String get noEmailAvailable => 'لا يوجد بريد إلكتروني لهذا الحساب.';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get appearanceDark => 'داكن · أكثر غمراً';

  @override
  String get appearanceLight => 'فاتح · أكثر إشراقاً';

  @override
  String get roleStudent => 'طالب';

  @override
  String get roleAdmin => 'مشرف';

  @override
  String get statusActive => 'نشط';

  @override
  String get statusDisabled => 'معطّل';

  @override
  String get statusDeleted => 'محذوف';

  @override
  String get signOutSession => 'إنهاء الجلسة';

  @override
  String get signOutSecurely => 'تسجيل خروج آمن';

  @override
  String get leaveDeviceSafely => 'مغادرة هذا الجهاز بأمان؟';

  @override
  String signingOutAccount(String name) {
    return 'أنت تسجّل خروج حساب $name.';
  }

  @override
  String get sessionTokenRemoved =>
      'سيتم إزالة رمز الجلسة وبيانات الحساب المخزنة مؤقتاً من هذا الجهاز. سجلك محفوظ في حسابك السحابي.';

  @override
  String get everythingSecure =>
      'كل شيء آمن.\nالأجهزة الأخرى المسجّلة لا تتأثر.';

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
      'لا يمكن التراجع عن هذا الإجراء.\nسيتم حذف ملفك وبيانات حسابك وسجل تعلمك المتزامن نهائياً.';

  @override
  String get accountToBeDeleted => 'الحساب المراد حذفه';

  @override
  String get deletionScopeSummary =>
      'سيتم حذف ملفك وسجلات حسابك. الدروس العامة المحفوظة على هذا الجهاز تبقى متاحة دون اتصال ولا تحتوي على بيانات شخصية.';

  @override
  String get deletionWarning => 'سيُحذف ملفك وسجل تعلمك نهائياً.';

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
  String get accountDeletedLocalCleanupFailed =>
      'تم حذف حسابك، لكن تعذّر على هذا الجهاز مسح الجلسة القديمة. افتح التطبيق مجدداً وسجّل الدخول إذا طُلب منك.';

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
  String get progressTrackingUnavailable =>
      'تتبّع التقدم غير متاح في هذا الإصدار بعد. سجل قراءتك لا يُقيَّم ولا يُزامَن.';

  @override
  String get learningPreferences => 'تفضيلات التعلم';

  @override
  String get appLanguage => 'لغة التطبيق';

  @override
  String get appearance => 'المظهر';

  @override
  String get offlineDirectories => 'المحتوى دون اتصال';

  @override
  String get offlineContentInfo =>
      'تُحفظ الدروس المعتمدة على هذا الجهاز بعد فتحها.';

  @override
  String get accountAndSecurity => 'الحساب والأمان';

  @override
  String get changePassword => 'تغيير كلمة المرور';

  @override
  String get changePasswordInfo =>
      'استخدم «نسيت كلمة المرور؟» في شاشة الدخول لإعادة تعيينها.';

  @override
  String get privacyAndData => 'الخصوصية والبيانات';

  @override
  String get privacyInfo =>
      'ملفك محفوظ في مستند حسابك الخاص ولا يُشارك مع أحد.';

  @override
  String get deleteAccount => 'حذف الحساب';

  @override
  String get editDisplayName => 'تعديل الاسم الظاهر';

  @override
  String get displayName => 'الاسم الظاهر';

  @override
  String get profileNameInvalid =>
      'يجب أن يكون الاسم الظاهر بين حرف واحد و80 حرفاً.';

  @override
  String get profileOfflineNotice =>
      'يُعرض اسم الحساب المخزّن على هذا الجهاز. أعد الاتصال لتحميل ملفك المحفوظ.';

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
      'أنشئ حساباً مجانياً لملفك الخاص والوصول إلى كل دورة مفتوحة.';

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
  String welcomeBackName(String name) {
    return 'مرحباً بعودتك، $name';
  }

  @override
  String get yourLearningPath => 'مسار تعلمك';

  @override
  String get continueLearning => 'متابعة التعلم';

  @override
  String continueWithCourse(String course) {
    return 'تابع مع $course';
  }

  @override
  String get openCourse => 'افتح الدورة';

  @override
  String get navLearn => 'تعلّم';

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
  String get lessonContextLabel => 'سياق الدرس';

  @override
  String get aiTutorUnavailableTitle => 'المدرّب الذكي غير متاح بعد';

  @override
  String get aiTutorUnavailableBody =>
      'هذا الإصدار لا يحتوي على خدمة ذكاء اصطناعي. عند إضافة المدرّب سيعمل محلياً على جهازك ويجيب عن أسئلة الدرس الذي تقرأه.';

  @override
  String get aiTutorPrivacyNote =>
      'لا يُرسل أي سؤال إلى مزوّد ذكاء اصطناعي خارجي في هذا الإصدار، ولا تُعرض إجابة محاكاة على أنها حقيقية.';

  @override
  String get stillAvailableTitle => 'ما يزال يعمل';

  @override
  String get stillAvailableBody =>
      'فهرس الدورات، وكل درس معتمد، والقراءة دون اتصال، وملفك، وحاسبة الشبكات الفرعية دون اتصال تعمل جميعها بشكل طبيعي.';

  @override
  String get offlineNetworkToolkit => 'مجموعة أدوات الشبكة دون اتصال';

  @override
  String get subnetCalculator => 'حاسبة الشبكات الفرعية';

  @override
  String get offlineOnDevice => '100% دون اتصال · على الجهاز';

  @override
  String get calculateIpv4Subnet =>
      'احسب شبكة IPv4 فرعية، افحص القيم الثنائية، وخطط شبكات غير متساوية باستخدام VLSM.';

  @override
  String get ipv4Subnet => 'شبكة IPv4 فرعية';

  @override
  String get ipv4Address => 'عنوان IPv4';

  @override
  String get prefixLengthCidr => 'طول البادئة / CIDR';

  @override
  String get calculateSubnet => 'احسب الشبكة الفرعية';

  @override
  String get eachOctetMustBeNumber => 'يجب أن يكون كل جزء رقماً من 0 إلى 255.';

  @override
  String get usePrefixBetween => 'استخدم بادئة بين /0 و /32.';

  @override
  String get noResultsGenerated =>
      'لم يتم إنشاء نتائج. صحح عنوان IP والبادئة. النتائج السابقة مخفية لتجنب استخدام قيم غير صالحة.';

  @override
  String get subnetResults => 'نتائج الشبكة الفرعية';

  @override
  String get copyAll => 'نسخ الكل';

  @override
  String get copiedResults => 'تم نسخ النتائج إلى الحافظة.';

  @override
  String get copyFailed => 'الحافظة غير متاحة على هذا الجهاز.';

  @override
  String get networkAddress => 'عنوان الشبكة';

  @override
  String get subnetMaskLabel => 'قناع الشبكة الفرعية';

  @override
  String get wildcardMask => 'القناع العكسي';

  @override
  String get usableHostRange => 'نطاق المضيفين الصالحين';

  @override
  String get broadcastAddress => 'عنوان البث';

  @override
  String get notAvailableLabel => 'لا ينطبق';

  @override
  String addressesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنواناً',
      one: 'عنوان واحد',
    );
    return '$_temp0';
  }

  @override
  String usableHostsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مضيفاً صالحاً',
      one: 'مضيف صالح واحد',
    );
    return '$_temp0';
  }

  @override
  String get pointToPointNotice =>
      'رابط نقطة إلى نقطة /31: كلا العنوانين صالحان (RFC 3021).';

  @override
  String get hostRouteNotice =>
      'مسار مضيف /32: عنوان واحد، بلا عنوان شبكة أو بث منفصل.';

  @override
  String get binaryConversion => 'التحويل الثنائي';

  @override
  String get ipAddress4x8bits => 'عنوان IP · 4 × 8 بتات';

  @override
  String get subnetMaskNetworkBits => 'قناع الشبكة الفرعية · بتات الشبكة';

  @override
  String get vlsmPlanner => 'مخطط VLSM';

  @override
  String vlsmDescription(String cidr) {
    return 'قسّم $cidr إلى شبكات غير متساوية. أدخل عدد المضيفين الصالحين لكل شبكة مفصولاً بفواصل.';
  }

  @override
  String get vlsmHostsHint => 'مثال: 100، 50، 20، 2';

  @override
  String get planSubnets => 'خطط الشبكات';

  @override
  String get vlsmHostCountInvalid => 'أدخل أعداداً صحيحة أكبر من 0.';

  @override
  String get vlsmNoSubnets => 'أدخل متطلب مضيفين واحداً على الأقل.';

  @override
  String vlsmDoesNotFit(int hosts, String cidr) {
    return '$hosts مضيفاً لا تتسع داخل $cidr.';
  }

  @override
  String vlsmSubnetLabel(int index) {
    return 'الشبكة $index';
  }

  @override
  String vlsmRequiredHosts(int count) {
    return '$count مضيفاً مطلوباً';
  }

  @override
  String get freeAccount => 'حساب مجاني';

  @override
  String get fullName => 'الاسم الكامل';

  @override
  String get fullNameHint => 'اسمك الكامل';

  @override
  String get confirmPassword => 'تأكيد كلمة المرور';

  @override
  String get createMyAccount => 'إنشاء حسابي';

  @override
  String get startYourLearningPath => 'ابدأ مسار تعلمك';

  @override
  String get iAgreeTerms => 'أوافق على شروط الخدمة وسياسة الخصوصية.';

  @override
  String get termsRequired =>
      'الرجاء الموافقة على الشروط وسياسة الخصوصية لإنشاء حساب.';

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
  String get pleaseEnterValidEmailShort => 'الرجاء إدخال بريد إلكتروني صالح.';

  @override
  String get thisEmailAlreadyRegistered => 'هذا البريد الإلكتروني مسجل بالفعل.';

  @override
  String get useAtLeast8Chars =>
      'استخدم 8 أحرف على الأقل، مع أحرف كبيرة وصغيرة، رقم ورمز.';

  @override
  String get strongPassword => '12 حرفاً · كلمة مرور قوية';

  @override
  String get pleaseEnterFullName => 'الرجاء إدخال اسمك الكامل.';

  @override
  String get passwordResetNeedsEmail =>
      'أدخل بريدك الإلكتروني أولاً، ثم اضغط «نسيت كلمة المرور؟» مجدداً.';

  @override
  String passwordResetSent(String email) {
    return 'إذا كان هناك حساب مرتبط بـ $email، فرابط إعادة تعيين كلمة المرور في طريقه إليك.';
  }

  @override
  String get passwordResetFailed =>
      'تعذّر إرسال بريد إعادة تعيين كلمة المرور. حاول مرة أخرى.';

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
  String get accessRestricted => 'وصول مقيّد';

  @override
  String get checkpointPreview => 'معاينة نقطة التحقق';

  @override
  String get checkpointPreviewNotice =>
      'التحقق من الإجابات غير مفعّل في هذا الإصدار، لذلك لا تُسجّل أي درجة.';

  @override
  String get viewAssessmentStatus => 'تحقق من التوفر';

  @override
  String get askAiTutorAboutLesson => 'اسأل المدرّب الذكي عن هذا الدرس';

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
    return 'الدورة $order · $title';
  }

  @override
  String lessonOf(int order, int total) {
    return 'الدرس $order من $total';
  }

  @override
  String contentVersionLabel(String version) {
    return 'إصدار المحتوى $version';
  }

  @override
  String offlineCopyNotice(String version) {
    return 'نسخة دون اتصال من إصدار المحتوى $version.';
  }

  @override
  String get offlineNoContent =>
      'أنت دون اتصال ولم يُحفظ شيء على هذا الجهاز بعد. أعد الاتصال لتحميل الدروس.';

  @override
  String get contentUnavailable =>
      'هذا المحتوى غير متاح الآن. اسحب للتحديث أو حاول مرة أخرى.';

  @override
  String aiTutorLessonContext(String course, int order, String lesson) {
    return '$course\nالدرس $order · $lesson';
  }

  @override
  String get assessmentUnavailableTitle => 'نقاط التحقق المصحّحة غير متاحة بعد';

  @override
  String get assessmentUnavailableBody =>
      'يتيح هذا الإصدار قراءة كل درس معتمد، لكنه لا يصحّح إجابات نقاط التحقق ولا يسجّل نتائج اختبارات.';

  @override
  String get backToLesson => 'العودة إلى الدرس';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get createAccount => 'إنشاء حساب';

  @override
  String lessonsAndMinutes(int lessons, int minutes) {
    return '$lessons دروساً · $minutes دقيقة';
  }
}
