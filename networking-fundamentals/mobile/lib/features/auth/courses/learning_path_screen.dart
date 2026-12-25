import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/assessment_api.dart';
import '../../../core/api/assessment_models.dart' as assessment;
import '../../../main.dart';
import '../../content/data/content_repository.dart';
import '../../content/domain/content_models.dart';
import '../../profile/data/profile_repository.dart';
import 'course_detail_screen.dart';
import 'custom_bottom_nav_bar.dart';
import 'progress_views.dart';
import '../register_screen.dart';

/// The learner home: the real published catalog with real unlock state.
///
/// No progress percentages or lesson completion are invented here. The N3 read
/// contract only exposes the catalog and the per-course lock status, so the
/// screen shows exactly that.
class LearningPathScreen extends StatefulWidget {
  const LearningPathScreen({
    super.key,
    this.repository,
    this.profile,
    this.signedIn,
    this.assessmentApi,
  });

  final ContentRepository? repository;
  final ProfileDataSource? profile;
  final bool? signedIn;
  final AssessmentApi? assessmentApi;

  @override
  State<LearningPathScreen> createState() => _LearningPathScreenState();
}

class _LearningPathScreenState extends State<LearningPathScreen> {
  late final ContentRepository _repository;
  late final AssessmentApi _assessmentApi;
  late Future<_LearningPathView> _view;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ContentRepository();
    _assessmentApi = widget.assessmentApi ?? AssessmentApi();
    _view = _load();
  }

  Future<_LearningPathView> _load() async {
    final signedIn = _signedIn;
    final catalogFuture = _repository.fetchCatalog();
    final progressFuture = signedIn ? _loadProgress() : null;

    final catalog = await catalogFuture;
    final unlocked = <String, bool>{};

    for (final course in catalog.items) {
      unlocked[course.courseId] = await _repository.isCourseUnlocked(
        course.courseId,
      );
    }

    String? name;

    if (widget.profile != null) {
      try {
        name = (await widget.profile!.fetch()).displayName;
      } catch (_) {
        name = null;
      }
    }

    if (name == null || name.isEmpty) {
      name = _authDisplayName;
    }

    final progressLoad = progressFuture == null
        ? null
        : await progressFuture;

    return _LearningPathView(
      catalog: catalog,
      unlocked: unlocked,
      displayName: name,
      progress: progressLoad?.progress,
      progressFailure: progressLoad?.failure,
      hasProgress: progressLoad != null,
    );
  }

  Future<_ProgressLoad> _loadProgress() async {
    ApiResult<assessment.StudentProgressResponse> result;
    try {
      result = await _assessmentApi.getStudentProgress();
    } catch (_) {
      result = const ApiFailure(
        'UNEXPECTED_RESPONSE',
        'Unexpected response from the backend.',
        200,
      );
    }
    if (result is ApiSuccess<assessment.StudentProgressResponse>) {
      return _ProgressLoad(progress: result.data);
    }
    if (result is ApiFailure) {
      return _ProgressLoad(failure: result);
    }
    return const _ProgressLoad(
      failure: ApiFailure(
        'UNEXPECTED_RESPONSE',
        'Unexpected response from the backend.',
        200,
      ),
    );
  }

  String? get _authDisplayName {
    try {
      final name = FirebaseAuth.instance.currentUser?.displayName?.trim();
      return name == null || name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

  bool get _signedIn {
    if (widget.signedIn != null) {
      return widget.signedIn!;
    }

    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  void _reload() {
    setState(() {
      _view = _load();
    });
  }

  Future<void> _openCourse(BuildContext context, CourseSummary course) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CourseDetailScreen(
          course: course,
          repository: _repository,
          assessmentApi: _assessmentApi,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  void _showLockedMessage(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isGuest = !_signedIn;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text(
          l10n.accessRestricted,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          isGuest ? l10n.createAccountToUnlock : l10n.finishPreviousToUnlock,
          style: const TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          if (isGuest)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RegisterScreen(),
                  ),
                );
              },
              child: Text(l10n.createFreeAccount),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final languageCode = Localizations.localeOf(context).languageCode;
    final isArabic = languageCode == 'ar';

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: FutureBuilder<_LearningPathView>(
          future: _view,
          builder: (context, snapshot) {
            return Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0284C7)
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(
                                Icons.account_tree_outlined,
                                color: Color(0xFF0284C7),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.welcomeBackName(
                                      snapshot.data?.displayName ??
                                          l10n.learnerLabel,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 9,
                                      color: Colors.grey,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  Text(
                                    l10n.yourLearningPath,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => MyApp.maybeOf(context)?.changeLanguage(
                          isArabic ? const Locale('en') : const Locale('ar'),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFF1E293B)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          isArabic ? 'EN' : 'العربية',
                          style: const TextStyle(
                            color: Color(0xFF0284C7),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Expanded(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    )
                  else if (snapshot.hasError)
                    Expanded(child: _buildError(context, snapshot.error))
                  else if (snapshot.data == null ||
                      snapshot.data!.catalog.items.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          l10n.noCoursesPublished,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    )
                  else
                    ..._buildCatalog(context, snapshot.data!, languageCode),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const CustomBottomNavBar(currentIndex: 0),
    );
  }

  List<Widget> _buildCatalog(
    BuildContext context,
    _LearningPathView view,
    String languageCode,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final continueCourse = view.catalog.items.firstWhere(
      (course) => _isCourseOpen(view, course) && course.lessonCount > 0,
      orElse: () => view.catalog.items.first,
    );
    final showContinue = _isCourseOpen(view, continueCourse);

    return [
      if (view.catalog.fromCache)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                color: Colors.orange,
                size: 14,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.offlineCopyNotice(view.catalog.contentVersion),
                  style: const TextStyle(fontSize: 10, color: Colors.orange),
                ),
              ),
            ],
          ),
        ),

      if (view.progress != null && _hasAnyProgress(view.progress!)) ...[
        ProgressSummaryCard(progress: view.progress!),
        const SizedBox(height: 12),
      ] else if (view.progress != null) ...[
        const ProgressEmptyCard(),
        const SizedBox(height: 12),
      ] else if (view.hasProgress && view.progressFailure != null) ...[
        ProgressErrorCard(onRetry: _reload),
        const SizedBox(height: 12),
      ],

      if (showContinue)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B).withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF0284C7).withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      l10n.continueLearning,
                      style: const TextStyle(
                        fontSize: 9,
                        color: Color(0xFF0284C7),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.menu_book_outlined,
                    color: Color(0xFF0284C7),
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l10n.continueWithCourse(
                  continueCourse.title.resolve(languageCode),
                ),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.lessonsAndMinutes(
                  continueCourse.lessonCount,
                  continueCourse.estimatedMinutes,
                ),
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: ElevatedButton(
                  onPressed: () => _openCourse(context, continueCourse),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.openCourse,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      if (showContinue) const SizedBox(height: 16),

      Text(
        l10n.sixStepsStrongerFoundation,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
        ),
      ),
      const SizedBox(height: 8),

      Expanded(
        child: ListView.builder(
          itemCount: view.catalog.items.length,
          itemBuilder: (context, index) {
            final course = view.catalog.items[index];
            final serverCourse = view.courseProgress[course.courseId];
            final isOpen = _isCourseOpen(view, course);
            final statusLabel = serverCourse != null
                ? courseProgressStatusLabel(l10n, serverCourse.status)
                : (isOpen ? l10n.openBadge : l10n.lockedBadge);
            final total = view.catalog.items.length;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B)
                    .withValues(alpha: isOpen ? 0.5 : 0.25),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isOpen
                      ? const Color(0xFF0284C7).withValues(alpha: 0.3)
                      : const Color(0xFF1E293B),
                ),
              ),
              child: InkWell(
                key: ValueKey('learning-path-course-${course.courseId}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => isOpen
                    ? _openCourse(context, course)
                    : _showLockedMessage(context),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isOpen
                                    ? Icons.account_tree_outlined
                                    : Icons.lock_outline,
                                color: isOpen
                                    ? const Color(0xFF0284C7)
                                    : Colors.grey,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${course.order.toString().padLeft(2, '0')} / '
                                '${total.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isOpen
                                  ? const Color(0xFF0284C7)
                                        .withValues(alpha: 0.2)
                                  : Colors.grey.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 10,
                                color: isOpen
                                    ? const Color(0xFF0284C7)
                                    : Colors.grey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        course.title.resolve(languageCode),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isOpen ? Colors.white : Colors.grey[300],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.lessonsAndMinutes(
                          course.lessonCount,
                          course.estimatedMinutes,
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            isOpen
                                ? Icons.play_circle_outline
                                : Icons.lock_outline,
                            size: 13,
                            color: isOpen
                                ? const Color(0xFF0284C7)
                                : Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              isOpen
                                  ? l10n.openNow
                                  : _signedIn
                                  ? l10n.finishPreviousToUnlock
                                  : l10n.createAccountToUnlock,
                              style: TextStyle(
                                fontSize: 10,
                                color: isOpen
                                    ? const Color(0xFF0284C7)
                                    : Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget _buildError(BuildContext context, Object? error) {
    final l10n = AppLocalizations.of(context)!;
    final failure = error is ContentFailure ? error : null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              failure?.isOffline ?? false
                  ? Icons.cloud_off_outlined
                  : Icons.error_outline,
              color: Colors.grey,
              size: 28,
            ),
            const SizedBox(height: 10),
            Text(
              (failure?.isOffline ?? false)
                  ? l10n.offlineNoContent
                  : l10n.contentUnavailable,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _reload,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF0284C7)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                l10n.retry,
                style: const TextStyle(fontSize: 12, color: Color(0xFF0284C7)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _isCourseOpen(_LearningPathView view, CourseSummary course) {
  final serverCourse = view.courseProgress[course.courseId];
  if (serverCourse != null) {
    return serverCourse.status != 'locked';
  }
  return view.unlocked[course.courseId] ?? false;
}

bool _hasAnyProgress(assessment.StudentProgressResponse progress) {
  return progress.courses.isNotEmpty ||
      progress.lessons.isNotEmpty ||
      progress.quizzes.isNotEmpty;
}

class _ProgressLoad {
  const _ProgressLoad({this.progress, this.failure});

  final assessment.StudentProgressResponse? progress;
  final ApiFailure? failure;
}

class _LearningPathView {
  const _LearningPathView({
    required this.catalog,
    required this.unlocked,
    required this.displayName,
    required this.progress,
    required this.progressFailure,
    required this.hasProgress,
  });

  final VersionedContent<CourseSummary> catalog;
  final Map<String, bool> unlocked;
  final String? displayName;
  final assessment.StudentProgressResponse? progress;
  final ApiFailure? progressFailure;
  final bool hasProgress;

  Map<String, assessment.CourseProgressView> get courseProgress {
    final result = <String, assessment.CourseProgressView>{};
    final progress = this.progress;
    if (progress == null) {
      return result;
    }
    for (final course in progress.courses) {
      result[course.courseId] = course;
    }
    return result;
  }
}
