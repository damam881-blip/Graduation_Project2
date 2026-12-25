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
  String get checkpointTitle => 'نقطة التحقق';

  @override
  String get checkpointUnsaved => 'تم الاختيار محلياً — لم تُرسل الإجابة بعد.';

  @override
  String get checkpointSubmit => 'إرسال الإجابة';

  @override
  String get checkpointSubmitting => 'جارٍ إرسال الإجابة...';

  @override
  String get checkpointSavedCorrect => 'تم الحفظ — صحيح';

  @override
  String get checkpointSavedIncorrect => 'تم الحفظ — غير صحيح';

  @override
  String get checkpointPassed => 'تم اجتياز نقطة التحقق';

  @override
  String get checkpointNotPassed => 'لم تُجتز نقطة التحقق';

  @override
  String get checkpointAlreadyPassed => 'تم اجتياز نقطة التحقق هذه مسبقاً.';

  @override
  String get checkpointTryAgain => 'حاول مرة أخرى';

  @override
  String get checkpointExplanation => 'الشرح';

  @override
  String get checkpointUnavailable =>
      'نقطة التحقق هذه تنقصها معرفات مطلوبة ولا يمكن إرسالها.';

  @override
  String get checkpointErrorNetwork =>
      'تعذّر الوصول إلى الخادم. لم تُحفظ إجابتك. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get checkpointErrorTimeout =>
      'لم يستجب الخادم في الوقت المحدد. لم تُحفظ إجابتك. حاول مرة أخرى.';

  @override
  String get checkpointErrorUnauthenticated =>
      'سجّل الدخول لإرسال إجابتك. لم تُحفظ إجابتك.';

  @override
  String get checkpointErrorInvalidToken =>
      'انتهت صلاحية جلستك. سجّل الدخول مجدداً لإرسال إجابتك. لم تُحفظ إجابتك.';

  @override
  String get checkpointErrorServiceUnavailable =>
      'خدمة التقييم غير متاحة مؤقتاً. لم تُحفظ إجابتك. حاول مرة أخرى.';

  @override
  String get checkpointErrorInvalidRequest =>
      'تعذّر إرسال هذه الإجابة. تحقق من اختيارك وحاول مرة أخرى. لم تُحفظ إجابتك.';

  @override
  String get checkpointErrorNotFound =>
      'نقطة التحقق هذه لم تعد متاحة في محتوى الدرس النشط. أعد تحميل الدرس وحاول مرة أخرى.';

  @override
  String get checkpointErrorIdempotencyConflict =>
      'تعارض هذا الإرسال مع طلب سابق. أعد اختيار إجابتك أو أعد تحميل الدرس.';

  @override
  String get checkpointErrorUnexpectedResponse =>
      'أعاد الخادم استجابة غير متوقعة. لم تُحفظ إجابتك. حاول مرة أخرى.';

  @override
  String get checkpointErrorGeneric =>
      'تعذّر إرسال إجابتك ولم تُحفظ. حاول مرة أخرى.';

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

  @override
  String get lessonQuizTitle => 'اختبار الدرس';

  @override
  String get finalQuizTitle => 'الاختبار النهائي';

  @override
  String get lessonQuizCardBody =>
      'أجب عن اختبار الدرس قبل انتهاء الوقت. تُحتسب الإجابات المحفوظة فقط.';

  @override
  String get finalQuizCardBody =>
      'أدِّ الاختبار النهائي للدورة قبل انتهاء الوقت. تُحتسب الإجابات المحفوظة فقط.';

  @override
  String get quizStart => 'بدء الاختبار';

  @override
  String get quizUnavailableIdentifier =>
      'هذا الاختبار غير متاح لأن معرّفه مفقود.';

  @override
  String get quizLoading => 'جارٍ تحميل الاختبار...';

  @override
  String get quizLoadingQuestion => 'جارٍ تحميل السؤال...';

  @override
  String quizQuestionProgress(int current, int total) {
    return 'السؤال $current من $total';
  }

  @override
  String quizTimeRemaining(String time) {
    return 'الوقت المتبقي: $time';
  }

  @override
  String get quizTypeMultipleChoice => 'اختيار من متعدد';

  @override
  String get quizTypeTrueFalse => 'صح / خطأ';

  @override
  String get quizChooseAnswer => 'اختر إجابة ثم احفظها.';

  @override
  String get quizUnsavedSelection => 'تم الاختيار محلياً — لم تُحفظ بعد.';

  @override
  String get quizSaveAnswer => 'حفظ الإجابة';

  @override
  String get quizSavingAnswer => 'جارٍ حفظ الإجابة...';

  @override
  String get quizAnswerSaved => 'تم حفظ الإجابة';

  @override
  String get quizPrevious => 'السابق';

  @override
  String get quizNext => 'التالي';

  @override
  String get quizFinish => 'إنهاء الاختبار';

  @override
  String get quizFinishing => 'جارٍ إنهاء الاختبار...';

  @override
  String get quizBack => 'رجوع';

  @override
  String get quizRefreshStatus => 'تحديث الحالة';

  @override
  String get quizStay => 'البقاء';

  @override
  String get quizDiscard => 'تجاهل';

  @override
  String get quizDiscardSelectionTitle => 'تجاهل الاختيار غير المحفوظ؟';

  @override
  String get quizDiscardSelectionBody =>
      'لم تُحفظ إجابتك المختارة بعد. إذا غادرت هذا السؤال فسيُفقد الاختيار.';

  @override
  String get quizFinishUnsavedTitle => 'إنهاء دون حفظ؟';

  @override
  String get quizFinishUnsavedBody =>
      'لديك اختيار غير محفوظ في هذا السؤال. الإنهاء الآن يصحّح فقط الإجابات التي حفظها الخادم.';

  @override
  String get quizFinishWithoutSaving => 'إنهاء دون حفظ';

  @override
  String get quizVerifyingStatus => 'جارٍ التحقق من حالة الاختبار مع الخادم...';

  @override
  String get quizConnectionRequired => 'الاتصال مطلوب';

  @override
  String get quizTerminalTitle => 'تم إرسال الاختبار';

  @override
  String get quizTerminalBody => 'تم إرسال إجاباتك وتصحيحها من الخادم.';

  @override
  String get quizTerminalExpiredTitle => 'انتهى الوقت';

  @override
  String get quizTerminalExpiredBody =>
      'انتهى الوقت. أنهى الخادم محاولتك باستخدام الإجابات المحفوظة.';

  @override
  String get quizErrorNetwork =>
      'تعذّر الوصول إلى الخادم. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get quizErrorTimeout =>
      'استغرق الخادم وقتاً طويلاً للاستجابة. حاول مرة أخرى.';

  @override
  String get quizErrorUnauthenticated => 'سجّل الدخول لإجراء اختبار.';

  @override
  String get quizErrorInvalidToken =>
      'انتهت صلاحية جلستك. سجّل الدخول مجدداً للمتابعة.';

  @override
  String get quizErrorForbidden =>
      'ليس لديك صلاحية للوصول إلى هذا الاختبار حالياً.';

  @override
  String get quizErrorNotFound => 'هذا الاختبار غير متاح في المحتوى النشط.';

  @override
  String get quizErrorConflict =>
      'تغيّرت حالة الاختبار. حدّث الحالة أو حاول مرة أخرى.';

  @override
  String get quizErrorCooldown =>
      'هذا الاختبار غير متاح مؤقتاً. حاول مرة أخرى بعد انتهاء فترة الانتظار.';

  @override
  String get quizErrorRevisionConflict =>
      'تغيّرت إجابتك على الخادم. تم تحديث السؤال؛ اختر إجابتك مرة أخرى.';

  @override
  String get quizErrorIdempotencyConflict =>
      'تعارض هذا الطلب مع محاولة سابقة. اختر إجابتك مرة أخرى.';

  @override
  String get quizErrorServiceUnavailable =>
      'خدمة التقييم غير متاحة مؤقتاً. حاول مرة أخرى.';

  @override
  String get quizErrorInvalidRequest =>
      'تعذّر إكمال هذا الطلب. تحقق من الاختبار وحاول مرة أخرى.';

  @override
  String get quizErrorUnexpectedResponse =>
      'أعاد الخادم استجابة غير متوقعة. حاول مرة أخرى.';

  @override
  String get quizErrorGeneric => 'تعذّر إكمال طلب الاختبار. حاول مرة أخرى.';

  @override
  String get quizResultTitle => 'نتيجة الاختبار';

  @override
  String get quizResultPassed => 'ناجح';

  @override
  String get quizResultFailed => 'غير ناجح';

  @override
  String get quizResultScoreLabel => 'النتيجة';

  @override
  String quizResultCorrectCount(int correct, int total) {
    return '$correct من $total صحيحة';
  }

  @override
  String get quizResultFinalizedAt => 'تم الإنهاء في';

  @override
  String get quizResultReviewTitle => 'مراجعة الإجابات';

  @override
  String quizResultQuestionLabel(int number) {
    return 'السؤال $number';
  }

  @override
  String get quizResultYourAnswer => 'إجابتك';

  @override
  String get quizResultCorrectAnswer => 'الإجابة الصحيحة';

  @override
  String get quizResultNoAnswer => 'لم تُجب';

  @override
  String get quizResultCorrect => 'صحيحة';

  @override
  String get quizResultIncorrect => 'خاطئة';

  @override
  String get quizResultExplanation => 'التفسير';

  @override
  String get quizResultNoExplanation => 'لا يوجد تفسير متاح.';

  @override
  String get quizResultNoReview => 'لم تُعَد أي عناصر للمراجعة.';

  @override
  String get progressTitle => 'تقدمك';

  @override
  String get progressLoading => 'جارٍ تحميل التقدم...';

  @override
  String get progressUnavailable => 'التقدم غير متاح الآن. حاول مرة أخرى.';

  @override
  String get progressEmpty => 'لم يُسجَّل أي تقدم بعد.';

  @override
  String progressCompletedLessonsCount(int count) {
    return 'الدروس المكتملة: $count';
  }

  @override
  String progressPassedQuizzesCount(int count) {
    return 'الاختبارات الناجحة: $count';
  }

  @override
  String progressSummaryLessons(int completed, int total) {
    return 'اكتمل $completed من $total درساً';
  }

  @override
  String get progressStatusInProgress => 'قيد التقدم';

  @override
  String get progressStatusCompleted => 'مكتمل';

  @override
  String get progressLessonCheckpointPassed => 'تم اجتياز نقطة التحقق';

  @override
  String get progressLessonCheckpointPending => 'لم تُجتَز نقطة التحقق';

  @override
  String get progressLessonQuizPassed => 'تم اجتياز اختبار الدرس';

  @override
  String get progressLessonQuizPending => 'لم يُجتَز اختبار الدرس';

  @override
  String get progressLessonCompleted => 'اكتمل الدرس';

  @override
  String progressFinalBestScore(int correct, int total) {
    return 'أفضل نتيجة للاختبار النهائي: $correct من $total';
  }

  @override
  String progressQuizBestPercent(int percent) {
    return 'أفضل نتيجة: $percent%';
  }

  @override
  String progressQuizAttemptsUsed(int used) {
    return 'المحاولات المستخدمة في هذه الدورة: $used';
  }

  @override
  String progressQuizCooldownUntil(String time) {
    return 'المحاولة التالية بعد $time';
  }

  @override
  String get progressQuizPassed => 'تم اجتياز الاختبار النهائي';

  @override
  String get progressQuizNotPassed => 'لم يُجتَز الاختبار النهائي';

  @override
  String get aiTutorTitle => 'مدرّس الشبكات';

  @override
  String get aiTutorSubtitle => 'مدرّس محلي يستند إلى محتوى الدورة المعتمد';

  @override
  String get aiTutorGeneralMode => 'عام';

  @override
  String get aiTutorCourseMode => 'الدورة';

  @override
  String get aiTutorInputHint => 'اسأل عن أساسيات الشبكات...';

  @override
  String get aiTutorSend => 'إرسال';

  @override
  String get aiTutorThinking => 'جارٍ التفكير...';

  @override
  String get aiTutorBlockedTitle => 'المدرّس متوقف أثناء الاختبارات';

  @override
  String get aiTutorBlockedBody =>
      'المحادثة مخفية أثناء سير الاختبار. أنهِ الاختبار أو غادره للمتابعة.';

  @override
  String get aiTutorErrorNetwork =>
      'تعذّر الوصول إلى المدرّس. تحقّق من الاتصال وأعد المحاولة.';

  @override
  String get aiTutorErrorUnavailable =>
      'المدرّس غير متاح مؤقتًا. أعد المحاولة لاحقًا.';

  @override
  String get aiTutorErrorBusy =>
      'ترسل الرسائل بسرعة كبيرة. انتظر قليلًا وأعد المحاولة.';

  @override
  String get aiTutorErrorAuth => 'سجّل الدخول لاستخدام المدرّس.';

  @override
  String get aiTutorErrorGeneric => 'تعذّر على المدرّس الإجابة عن هذا الطلب.';

  @override
  String get aiTutorRetry => 'إعادة المحاولة';

  @override
  String get aiTutorSources => 'المصادر';

  @override
  String get aiTutorNotGrounded => 'غير موجود في محتوى الدورة المعتمد';

  @override
  String get aiTutorEmptyTitle => 'اطرح سؤالك الأول';

  @override
  String get aiTutorEmptyBody =>
      'تأتي الإجابات من الدروس المعتمدة فقط وتُظهر أقسام المصدر.';

  @override
  String get aiTutorSuggestion1 => 'ما هي نطاقات عناوين IPv4 الخاصة؟';

  @override
  String get aiTutorSuggestion2 => 'كيف يعمل DHCP؟';

  @override
  String get aiTutorSuggestion3 => 'ما الفرق بين السويتش والراوتر؟';

  @override
  String get aiTutorPrivacyUpdated =>
      'يُحفظ سجل المحادثة في الذاكرة لهذه الجلسة فقط ويُمسح عند تسجيل الخروج.';

  @override
  String get aiTutorClear => 'مسح المحادثة';

  @override
  String get aiTutorYou => 'أنت';

  @override
  String get aiTutorAssistant => 'المدرّس';

  @override
  String get aiTutorModelGrounded => 'إجابة مستندة إلى الدروس المعتمدة';
}
