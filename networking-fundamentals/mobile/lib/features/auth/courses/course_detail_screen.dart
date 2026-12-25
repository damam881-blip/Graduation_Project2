import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/assessment_api.dart';
import '../../../core/api/assessment_models.dart' as assessment;
import '../../content/data/content_repository.dart';
import '../../content/domain/content_models.dart';
import 'lesson_reader_screen.dart';
import 'progress_views.dart';
import 'quiz_attempt_store.dart';
import 'quiz_screen.dart';
import 'quiz_timer.dart';

class CourseDetailScreen extends StatefulWidget {
  const CourseDetailScreen({
    super.key,
    required this.course,
    this.repository,
    this.assessmentApi,
    this.quizAttemptStore,
    this.quizCurrentUid,
    this.quizMonotonicClock,
    this.quizWallClock,
  });

  final CourseSummary course;
  final ContentRepository? repository;
  final AssessmentApi? assessmentApi;
  final QuizAttemptStore? quizAttemptStore;
  final String? Function()? quizCurrentUid;
  final MonotonicClock? quizMonotonicClock;
  final WallClock? quizWallClock;

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  late final ContentRepository _repository;
  late final AssessmentApi _assessmentApi;

  late Future<_CourseDetailView> _view;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ContentRepository();
    _assessmentApi = widget.assessmentApi ?? AssessmentApi();
    _view = _load();
  }

  bool get _shouldLoadProgress {
    if (widget.assessmentApi != null || widget.quizCurrentUid != null) {
      return true;
    }
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  Future<_CourseDetailView> _load() async {
    final loadProgress = _shouldLoadProgress;
    final lessonsFuture = _repository.fetchLessons(widget.course.courseId);
    final progressFuture = loadProgress
        ? _loadProgress()
        : Future.value(const _ProgressLoad());
    final lessons = await lessonsFuture;
    final progress = await progressFuture;
    return _CourseDetailView(
      lessons: lessons,
      progress: progress.progress,
      progressFailure: progress.failure,
      attemptedProgress: loadProgress,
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

  void _reload() {
    setState(() {
      _view = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final languageCode = Localizations.localeOf(context).languageCode;
    final isArabic = languageCode == 'ar';

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      l10n.moduleDetails(
                        widget.course.order.toString().padLeft(2, '0'),
                      ),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.grey,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  widget.course.title.resolve(languageCode),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.course.description.resolve(languageCode),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.courseContent,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.lessonsAndMinutes(
                              widget.course.lessonCount,
                              widget.course.estimatedMinutes,
                            ),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.openBadge,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF0284C7),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: FutureBuilder<_CourseDetailView>(
                    future: _view,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF0284C7),
                          ),
                        );
                      }

                      if (snapshot.hasError) {
                        return _buildError(context, snapshot.error);
                      }

                      final view = snapshot.data;
                      if (view == null) {
                        return _buildError(context, null);
                      }

                      final lessons = view.lessons.items;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (view.attemptedProgress) ...[
                            _buildProgressSection(context, view),
                            const SizedBox(height: 16),
                          ],
                          Text(
                            l10n.lessonsInThisModule,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: lessons.isEmpty
                                ? Center(
                                    child: Text(
                                      l10n.noPublishedLessons,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    itemCount: lessons.length,
                                    itemBuilder: (context, index) {
                                      return _buildLessonTile(
                                        context,
                                        lessons[index],
                                        languageCode,
                                        view,
                                      );
                                    },
                                  ),
                          ),
                          const SizedBox(height: 14),
                          _buildFinalQuizCard(context, l10n, view),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  assessment.LessonProgressView? _lessonProgress(
    _CourseDetailView view,
    String lessonId,
  ) {
    final progress = view.progress;
    if (progress == null) {
      return null;
    }
    for (final lesson in progress.lessons) {
      if (lesson.lessonId == lessonId) {
        return lesson;
      }
    }
    return null;
  }

  assessment.QuizProgressView? _quizProgress(
    _CourseDetailView view,
    String quizId,
  ) {
    final progress = view.progress;
    if (progress == null || quizId.trim().isEmpty) {
      return null;
    }
    for (final quiz in progress.quizzes) {
      if (quiz.quizId == quizId) {
        return quiz;
      }
    }
    return null;
  }

  assessment.CourseProgressView? _courseProgress(_CourseDetailView view) {
    final progress = view.progress;
    if (progress == null) {
      return null;
    }
    for (final course in progress.courses) {
      if (course.courseId == widget.course.courseId) {
        return course;
      }
    }
    return null;
  }

  Widget _buildProgressSection(
    BuildContext context,
    _CourseDetailView view,
  ) {
    final l10n = AppLocalizations.of(context)!;
    if (view.progressFailure != null) {
      return ProgressErrorCard(onRetry: _reload);
    }
    final progress = view.progress;
    if (progress == null) {
      return const ProgressEmptyCard();
    }

    final courseProgress = _courseProgress(view);
    final courseLessons = progress.lessons
        .where((lesson) => lesson.courseId == widget.course.courseId)
        .toList(growable: false);
    final finalQuizId = (widget.course.finalQuizId ?? '').trim();
    final finalQuizProgress = _quizProgress(view, finalQuizId);

    if (courseProgress == null &&
        courseLessons.isEmpty &&
        finalQuizProgress == null) {
      return const ProgressEmptyCard();
    }

    final completedLessons = courseLessons
        .where((lesson) => lesson.isCompleted)
        .length;
    final totalLessons = view.lessons.items.length;

    return Container(
      key: const ValueKey('course-progress-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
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
              Row(
                children: [
                  const Icon(
                    Icons.insights_outlined,
                    color: Color(0xFF0284C7),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.progressTitle,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              if (courseProgress != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    courseProgressStatusLabel(l10n, courseProgress.status),
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF0284C7),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          if (totalLessons > 0) ...[
            const SizedBox(height: 8),
            Text(
              l10n.progressSummaryLessons(completedLessons, totalLessons),
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
          if (courseProgress?.finalBestScore != null) ...[
            const SizedBox(height: 6),
            Text(
              l10n.progressFinalBestScore(
                courseProgress!.finalBestScore!,
                courseProgress.finalBestTotal,
              ),
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
          if (finalQuizProgress != null) ...[
            const SizedBox(height: 8),
            _buildQuizProgressDetails(l10n, finalQuizProgress),
          ],
        ],
      ),
    );
  }

  Widget _buildQuizProgressDetails(
    AppLocalizations l10n,
    assessment.QuizProgressView quiz,
  ) {
    final passed = quiz.passedAt != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              passed ? Icons.check_circle_outline : Icons.radio_button_unchecked,
              color: passed ? Colors.green : Colors.grey,
              size: 14,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                passed ? l10n.progressQuizPassed : l10n.progressQuizNotPassed,
                style: TextStyle(
                  fontSize: 11,
                  color: passed ? Colors.green : Colors.grey,
                ),
              ),
            ),
          ],
        ),
        if (quiz.bestScorePercent != null) ...[
          const SizedBox(height: 4),
          Text(
            l10n.progressQuizBestPercent(quiz.bestScorePercent!),
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          l10n.progressQuizAttemptsUsed(quiz.cycleAttemptsUsed),
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
        if (quiz.cooldownUntil != null) ...[
          const SizedBox(height: 4),
          Text(
            l10n.progressQuizCooldownUntil(
              formatProgressTimestamp(quiz.cooldownUntil!),
            ),
            style: const TextStyle(fontSize: 11, color: Colors.orange),
          ),
        ],
      ],
    );
  }

  Future<void> _openFinalQuiz(BuildContext context, String quizId) async {
    final l10n = AppLocalizations.of(context)!;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QuizScreen(
          quizId: quizId,
          quizType: QuizType.finalQuiz,
          quizTitle: l10n.finalQuizTitle,
          assessmentApi: widget.assessmentApi,
          attemptStore: widget.quizAttemptStore,
          currentUid: widget.quizCurrentUid,
          monotonicClock: widget.quizMonotonicClock,
          wallClock: widget.quizWallClock,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Widget _buildFinalQuizCard(
    BuildContext context,
    AppLocalizations l10n,
    _CourseDetailView view,
  ) {
    final quizId = (widget.course.finalQuizId ?? '').trim();
    final available = quizId.isNotEmpty;
    final finalQuizProgress = _quizProgress(view, quizId);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.emoji_events_outlined,
                color: Color(0xFF0284C7),
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.finalQuizTitle,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.finalQuizCardBody,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.grey,
              height: 1.4,
            ),
          ),
          if (finalQuizProgress != null) ...[
            const SizedBox(height: 6),
            Text(
              finalQuizProgress.passedAt != null
                  ? l10n.progressQuizPassed
                  : l10n.progressQuizNotPassed,
              style: TextStyle(
                fontSize: 11,
                color: finalQuizProgress.passedAt != null
                    ? Colors.green
                    : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          if (!available) ...[
            const SizedBox(height: 8),
            Text(
              l10n.quizUnavailableIdentifier,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.orange,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 38,
            child: ElevatedButton(
              key: const ValueKey('course-final-quiz-button'),
              onPressed: available
                  ? () => _openFinalQuiz(context, quizId)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                disabledBackgroundColor: const Color(0xFF0284C7)
                    .withValues(alpha: 0.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                l10n.quizStart,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLessonTile(
    BuildContext context,
    LessonSummary lesson,
    String languageCode,
    _CourseDetailView view,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final progress = _lessonProgress(view, lesson.lessonId);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => LessonReaderScreen(
                course: widget.course,
                lesson: lesson,
                repository: _repository,
                assessmentApi: widget.assessmentApi,
                quizAttemptStore: widget.quizAttemptStore,
                quizCurrentUid: widget.quizCurrentUid,
                quizMonotonicClock: widget.quizMonotonicClock,
                quizWallClock: widget.quizWallClock,
              ),
            ),
          );
          if (mounted) {
            _reload();
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  progress?.isCompleted ?? false
                      ? Icons.check
                      : Icons.play_arrow,
                  color: progress?.isCompleted ?? false
                      ? Colors.green
                      : const Color(0xFF0284C7),
                  size: 18,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${lesson.order}. '
                      '${lesson.title.resolve(languageCode)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.minRead(lesson.estimatedMinutes),
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    if (progress != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (progress.isCompleted)
                            _buildProgressChip(
                              Icons.verified_outlined,
                              l10n.progressLessonCompleted,
                              Colors.green,
                            ),
                          _buildProgressChip(
                            progress.checkpointPassed
                                ? Icons.check_circle_outline
                                : Icons.radio_button_unchecked,
                            progress.checkpointPassed
                                ? l10n.progressLessonCheckpointPassed
                                : l10n.progressLessonCheckpointPending,
                            progress.checkpointPassed
                                ? Colors.green
                                : Colors.grey,
                          ),
                          _buildProgressChip(
                            progress.lessonQuizPassed
                                ? Icons.check_circle_outline
                                : Icons.radio_button_unchecked,
                            progress.lessonQuizPassed
                                ? l10n.progressLessonQuizPassed
                                : l10n.progressLessonQuizPending,
                            progress.lessonQuizPassed
                                ? Colors.green
                                : Colors.grey,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressChip(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: color),
        const SizedBox(width: 3),
        Text(label, style: TextStyle(fontSize: 9, color: color)),
      ],
    );
  }

  Widget _buildError(BuildContext context, Object? error) {
    final l10n = AppLocalizations.of(context)!;
    final failure = error is ContentFailure ? error : null;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            failure?.isOffline ?? false
                ? Icons.cloud_off_outlined
                : Icons.lock_outline,
            color: Colors.grey,
            size: 28,
          ),
          const SizedBox(height: 10),
          Text(
            failure?.message ?? l10n.noPublishedLessons,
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
    );
  }
}

class _ProgressLoad {
  const _ProgressLoad({this.progress, this.failure});

  final assessment.StudentProgressResponse? progress;
  final ApiFailure? failure;
}

class _CourseDetailView {
  const _CourseDetailView({
    required this.lessons,
    required this.progress,
    required this.progressFailure,
    required this.attemptedProgress,
  });

  final VersionedContent<LessonSummary> lessons;
  final assessment.StudentProgressResponse? progress;
  final ApiFailure? progressFailure;
  final bool attemptedProgress;
}
