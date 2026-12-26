import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/assessment_api.dart';
import '../../../core/api/assessment_models.dart' as assessment;
import '../../../main.dart';
import '../../content/data/content_repository.dart';
import '../../content/domain/content_models.dart';
import 'ai_tutor_screen.dart';
import 'checkpoint_idempotency.dart';
import 'learning_path_screen.dart';
import 'profile_screen.dart';
import 'quiz_attempt_store.dart';
import 'quiz_screen.dart';
import 'quiz_timer.dart';
import 'subnet_calculator_screen.dart';

/// Reads one lesson of the active content version and renders its sections.
///
/// Section kinds follow the content schema: `text`, `example`, `image` and
/// `video`. A video section renders its documented fallback text because the
/// MVP ships no video player. Approved lessons are also persisted locally by
/// [ContentRepository], which lets an opened lesson survive an app restart or
/// a lost connection. Checkpoint answers are submitted through [AssessmentApi]
/// and are only shown as saved after the backend confirms them.
class LessonReaderScreen extends StatefulWidget {
  const LessonReaderScreen({
    super.key,
    required this.course,
    required this.lesson,
    this.repository,
    this.assessmentApi,
    this.quizAttemptStore,
    this.quizCurrentUid,
    this.quizMonotonicClock,
    this.quizWallClock,
  });

  final CourseSummary course;
  final LessonSummary lesson;
  final ContentRepository? repository;
  final AssessmentApi? assessmentApi;
  final QuizAttemptStore? quizAttemptStore;
  final String? Function()? quizCurrentUid;
  final MonotonicClock? quizMonotonicClock;
  final WallClock? quizWallClock;

  @override
  State<LessonReaderScreen> createState() => _LessonReaderScreenState();
}

class _LessonReaderScreenState extends State<LessonReaderScreen> {
  late final ContentRepository _repository;
  late final AssessmentApi _assessmentApi;

  late Future<LessonContent> _content;
  String? _selectedOptionId;
  bool _submittingCheckpoint = false;
  assessment.CheckpointAnswerResponse? _checkpointResult;
  ApiFailure? _checkpointFailure;
  String? _checkpointIdempotencyKey;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ContentRepository();
    _assessmentApi = widget.assessmentApi ?? AssessmentApi();
    _content = _repository.fetchLesson(
      widget.course.courseId,
      widget.lesson.lessonId,
    );
  }

  void _reload() {
    setState(() {
      _content = _repository.fetchLesson(
        widget.course.courseId,
        widget.lesson.lessonId,
      );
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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 12.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(
                                Icons.arrow_back,
                                color: Colors.white,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              l10n.courseLabel(
                                widget.course.order.toString().padLeft(2, '0'),
                                widget.course.title
                                    .resolve(languageCode)
                                    .toUpperCase(),
                              ),
                              style: const TextStyle(
                                fontSize: 9,
                                color: Colors.grey,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        OutlinedButton(
                          onPressed: () => MyApp.of(context).changeLanguage(
                            isArabic ? const Locale('en') : const Locale('ar'),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF1E293B)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          child: Text(
                            isArabic ? 'EN' : 'عربي',
                            style: const TextStyle(
                              color: Color(0xFF0284C7),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.lesson.title.resolve(languageCode),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0284C7)
                                .withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            l10n.lessonOf(
                              widget.lesson.order,
                              widget.course.lessonCount,
                            ),
                            style: const TextStyle(
                              fontSize: 9,
                              color: Color(0xFF0284C7),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          l10n.minRead(widget.lesson.estimatedMinutes),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: widget.course.lessonCount == 0
                          ? 0
                          : (widget.lesson.order / widget.course.lessonCount)
                                .clamp(0.0, 1.0),
                      backgroundColor: const Color(0xFF1E293B),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF0284C7),
                      ),
                      minHeight: 3,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<LessonContent>(
                  future: _content,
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

                    final content = snapshot.data;

                    if (content == null) {
                      return Center(
                        child: Text(
                          l10n.noPublishedContent,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      );
                    }

                    return _buildContent(context, content, languageCode);
                  },
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            color: Color(0xFF0F172A),
            border: Border(top: BorderSide(color: Color(0xFF1E293B))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(context, Icons.menu_book, l10n.navLearn, true, () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const LearningPathScreen(),
                  ),
                );
              }),
              _buildNavItem(
                context,
                Icons.grid_view_outlined,
                l10n.navTools,
                false,
                () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SubnetCalculatorScreen(),
                    ),
                  );
                },
              ),
              _buildNavItem(
                context,
                Icons.psychology_outlined,
                l10n.navAiTutor,
                false,
                () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AiTutorScreen(),
                    ),
                  );
                },
              ),
              _buildNavItem(
                context,
                Icons.person_outline,
                l10n.navProfile,
                false,
                () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ProfileScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    LessonContent content,
    String languageCode,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (content.fromCache)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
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
                      l10n.offlineCopyNotice(content.contentVersion),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.orange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              const Icon(
                Icons.verified_outlined,
                color: Color(0xFF0284C7),
                size: 12,
              ),
              const SizedBox(width: 4),
              Text(
                l10n.contentVersionLabel(content.contentVersion),
                style: const TextStyle(fontSize: 9, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!content.summary.isEmpty) ...[
            Text(
              content.summary.resolve(languageCode),
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
          ],
          for (final section in content.sections) ...[
            _buildSection(context, section, languageCode),
            const SizedBox(height: 16),
          ],
          _buildAiTutorButton(context, content, languageCode),
          const SizedBox(height: 20),
          _buildCheckpoint(context, content, languageCode),
          const SizedBox(height: 20),
          _buildQuizEntry(context, content, languageCode),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildSection(
    BuildContext context,
    LessonSection section,
    String languageCode,
  ) {
    final l10n = AppLocalizations.of(context)!;
    switch (section.type) {
      case LessonSectionType.text:
        if (section.text.isEmpty) {
          return const SizedBox.shrink();
        }

        return MarkdownBody(
          data: section.text.resolve(languageCode),
          styleSheet: MarkdownStyleSheet(
            p: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.5),
            em: const TextStyle(fontStyle: FontStyle.italic),
            strong: const TextStyle(fontWeight: FontWeight.bold),
            code: const TextStyle(color: Color(0xFF7DD3FC)),
          ),
        );

      case LessonSectionType.example:
        if (section.text.isEmpty) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B).withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF0284C7).withValues(alpha: 0.3),
            ),
          ),
          child: MarkdownBody(
            data: section.text.resolve(languageCode),
            styleSheet: MarkdownStyleSheet(
              p: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.5),
              em: const TextStyle(fontStyle: FontStyle.italic),
              strong: const TextStyle(fontWeight: FontWeight.bold),
              code: const TextStyle(color: Color(0xFF7DD3FC)),
            ),
          ),
        );

      case LessonSectionType.image:
        final alt = section.alt?.resolve(languageCode) ?? '';
        final raw = (section.imageUrl ?? '').trim();
        final isSvg = Uri.tryParse(raw)?.path.toLowerCase().endsWith('.svg') ?? raw.toLowerCase().endsWith('.svg');
        final imageUri = Uri.tryParse(raw);
        final isLocalFile = imageUri?.scheme == 'file';
        final isNetwork = imageUri?.scheme == 'http' || imageUri?.scheme == 'https';
        final isLoopbackNetwork = isNetwork && (imageUri?.host == '127.0.0.1' || imageUri?.host == 'localhost' || imageUri?.host == '10.0.2.2');
        final assetPath = resolveLessonMediaAssetPath(raw);
        final bundledAssetPath = (assetPath != null && (!isNetwork || isLoopbackNetwork)) ? assetPath : null;

        Widget imageWidget;
        if (isSvg) {
          if (isLocalFile) {
            imageWidget = SvgPicture.file(File.fromUri(imageUri!), fit: BoxFit.contain,
              placeholderBuilder: (context) => const Center(child: CircularProgressIndicator(color: Color(0xFF0284C7), strokeWidth: 2)),
              errorBuilder: (context, error, stackTrace) => _buildImageFallback(alt));
          } else if (bundledAssetPath != null) {
            imageWidget = SvgPicture.asset(bundledAssetPath, fit: BoxFit.contain,
              placeholderBuilder: (context) => const Center(child: CircularProgressIndicator(color: Color(0xFF0284C7), strokeWidth: 2)),
              errorBuilder: (context, error, stackTrace) => isNetwork
                  ? SvgPicture.network(raw, fit: BoxFit.contain, errorBuilder: (c, e, st) => _buildImageFallback(alt))
                  : _buildImageFallback(alt));
          } else if (isNetwork) {
            imageWidget = SvgPicture.network(raw, fit: BoxFit.contain,
              placeholderBuilder: (context) => const Center(child: CircularProgressIndicator(color: Color(0xFF0284C7), strokeWidth: 2)),
              errorBuilder: (context, error, stackTrace) => assetPath != null
                  ? SvgPicture.asset(assetPath, fit: BoxFit.contain, errorBuilder: (c, e, st) => _buildImageFallback(alt))
                  : _buildImageFallback(alt));
          } else if (assetPath != null) {
            imageWidget = SvgPicture.asset(assetPath, fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => _buildImageFallback(alt));
          } else {
            imageWidget = _buildImageFallback(alt);
          }
        } else {
          if (isLocalFile) {
            imageWidget = Image.file(File.fromUri(imageUri!), fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => _buildImageFallback(alt));
          } else if (bundledAssetPath != null) {
            imageWidget = Image.asset(bundledAssetPath, fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => isNetwork
                  ? Image.network(raw, fit: BoxFit.contain, errorBuilder: (c, e, st) => _buildImageFallback(alt))
                  : _buildImageFallback(alt));
          } else if (isNetwork) {
            imageWidget = Image.network(raw, fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) => progress == null ? child : const Center(child: CircularProgressIndicator(color: Color(0xFF0284C7), strokeWidth: 2)),
              errorBuilder: (context, error, stackTrace) => assetPath != null
                  ? Image.asset(assetPath, fit: BoxFit.contain, errorBuilder: (c, e, st) => _buildImageFallback(alt))
                  : _buildImageFallback(alt));
          } else if (assetPath != null) {
            imageWidget = Image.asset(assetPath, fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => _buildImageFallback(alt));
          } else {
            imageWidget = _buildImageFallback(alt);
          }
        }

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B).withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF1E293B)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 160, maxHeight: 320),
                  child: SizedBox(width: double.infinity, child: imageWidget),
                ),
              ),
              if (section.caption != null && !section.caption!.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(section.caption!.resolve(languageCode), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                ),
              if (alt.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: Text(alt, style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                ),
            ],
          ),
        );

      case LessonSectionType.video:
        final videoId = section.videoId;
        final provider = (section.videoProvider ?? '').toLowerCase();
        final fallbackText = section.videoFallback?.resolve(languageCode) ?? section.text.resolve(languageCode);
        final watchUrl = section.videoUrl ?? (provider == 'youtube' && videoId != null ? 'https://www.youtube.com/watch?v=$videoId' : null);
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B).withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF1E293B)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.play_circle_outline, color: Color(0xFF0284C7), size: 18),
                  const SizedBox(width: 8),
                  Text(l10n.videoLesson, style: const TextStyle(fontSize: 9, color: Color(0xFF0284C7), fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 10),
              if (provider == 'youtube' && videoId != null && videoId.isNotEmpty)
                _YoutubeLessonPlayer(videoId: videoId)
              else
                Container(height: 180, alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFF0B1220), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.ondemand_video, color: Colors.grey, size: 36)),
              const SizedBox(height: 8),
              Text(fallbackText, style: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.5)),
              if (watchUrl != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final uri = Uri.parse(watchUrl);
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    },
                    icon: const Icon(Icons.open_in_new, size: 14, color: Color(0xFF7DD3FC)),
                    label: const Text('Open external video', style: TextStyle(fontSize: 11, color: Color(0xFF7DD3FC))),
                  ),
                ),
              ],
            ],
          ),
        );

      case LessonSectionType.unknown:
        return const SizedBox.shrink();
    }
  }

  Widget _buildImageFallback(String alt) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.image_not_supported_outlined,
              color: Colors.grey,
              size: 24,
            ),
            const SizedBox(height: 6),
            Text(
              alt,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiTutorButton(
    BuildContext context,
    LessonContent content,
    String languageCode,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.3),
        ),
      ),
      child: TextButton.icon(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AiTutorScreen(
                initialIsCourseContext: true,
                courseId: content.courseId,
                lessonId: content.lessonId,
                lessonTitle: l10n.aiTutorLessonContext(
                  widget.course.title.resolve(languageCode),
                  content.order,
                  content.title.resolve(languageCode),
                ),
              ),
            ),
          );
        },
        icon: const Icon(Icons.psychology, color: Color(0xFF0284C7), size: 18),
        label: Text(
          l10n.askAiTutorAboutLesson,
          style: const TextStyle(
            color: Color(0xFF0284C7),
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  bool _hasCheckpointIdentifiers(
    LessonContent content,
    LessonCheckpoint checkpoint,
  ) {
    return checkpoint.checkpointId.trim().isNotEmpty &&
        content.lessonId.trim().isNotEmpty;
  }

  bool _canSubmitCheckpoint(
    LessonContent content,
    LessonCheckpoint checkpoint,
  ) {
    final selected = _selectedOptionId;
    return !_submittingCheckpoint &&
        _hasCheckpointIdentifiers(content, checkpoint) &&
        selected != null &&
        selected.trim().isNotEmpty;
  }

  void _selectCheckpointOption(String optionId) {
    if (_submittingCheckpoint || optionId.trim().isEmpty) {
      return;
    }
    if (_selectedOptionId == optionId) {
      return;
    }
    setState(() {
      _selectedOptionId = optionId;
      _checkpointResult = null;
      _checkpointFailure = null;
      _checkpointIdempotencyKey = null;
    });
  }

  void _resetCheckpointAfterIncorrect() {
    if (_submittingCheckpoint) {
      return;
    }
    setState(() {
      _checkpointResult = null;
      _checkpointFailure = null;
      _checkpointIdempotencyKey = null;
    });
  }

  Future<void> _submitCheckpoint(LessonContent content) async {
    if (_submittingCheckpoint) {
      return;
    }
    final checkpoint = content.checkpoint;
    final selectedOptionId = _selectedOptionId;
    if (checkpoint == null ||
        selectedOptionId == null ||
        selectedOptionId.trim().isEmpty ||
        checkpoint.checkpointId.trim().isEmpty ||
        content.lessonId.trim().isEmpty) {
      return;
    }

    final idempotencyKey =
        _checkpointIdempotencyKey ?? generateCheckpointIdempotencyKey();
    _checkpointIdempotencyKey = idempotencyKey;

    setState(() {
      _submittingCheckpoint = true;
      _checkpointFailure = null;
      _checkpointResult = null;
    });

    ApiResult<assessment.CheckpointAnswerResponse> result;
    try {
      result = await _assessmentApi.submitCheckpointAnswer(
        checkpointId: checkpoint.checkpointId,
        lessonId: content.lessonId,
        selectedOptionId: selectedOptionId,
        idempotencyKey: idempotencyKey,
      );
    } catch (_) {
      result = const ApiFailure(
        'UNEXPECTED_RESPONSE',
        'Unexpected response from the backend.',
        200,
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _submittingCheckpoint = false;
      if (result is ApiSuccess<assessment.CheckpointAnswerResponse>) {
        _checkpointResult = result.data;
        _checkpointFailure = null;
      } else if (result is ApiFailure) {
        _checkpointFailure = result;
        _checkpointResult = null;
      }
    });
  }

  String _checkpointErrorMessage(ApiFailure failure, AppLocalizations l10n) {
    switch (failure.code) {
      case 'NETWORK_ERROR':
        return l10n.checkpointErrorNetwork;
      case 'NETWORK_TIMEOUT':
        return l10n.checkpointErrorTimeout;
      case 'UNAUTHENTICATED':
        return l10n.checkpointErrorUnauthenticated;
      case 'INVALID_TOKEN':
        return l10n.checkpointErrorInvalidToken;
      case 'SERVICE_UNAVAILABLE':
        return l10n.checkpointErrorServiceUnavailable;
      case 'INVALID_REQUEST':
        return l10n.checkpointErrorInvalidRequest;
      case 'NOT_FOUND':
        return l10n.checkpointErrorNotFound;
      case 'IDEMPOTENCY_KEY_CONFLICT':
        return l10n.checkpointErrorIdempotencyConflict;
      case 'UNEXPECTED_RESPONSE':
        return l10n.checkpointErrorUnexpectedResponse;
      default:
        return l10n.checkpointErrorGeneric;
    }
  }

  String _resolveCheckpointText(
    assessment.LocalizedText? text,
    String languageCode,
  ) {
    if (text == null) {
      return '';
    }
    if (languageCode == 'ar' && text.ar.trim().isNotEmpty) {
      return text.ar;
    }
    if (text.en.trim().isNotEmpty) {
      return text.en;
    }
    return text.ar;
  }

  String? _resolveLessonQuizId(LessonContent content) {
    final fromContent = content.quizId?.trim();
    if (fromContent != null && fromContent.isNotEmpty) {
      return fromContent;
    }
    final fromSummary = widget.lesson.quizId?.trim();
    if (fromSummary != null && fromSummary.isNotEmpty) {
      return fromSummary;
    }
    return null;
  }

  Widget _buildQuizEntry(
    BuildContext context,
    LessonContent content,
    String languageCode,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final quizId = _resolveLessonQuizId(content);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.lessonQuizTitle,
                style: const TextStyle(
                  fontSize: 9,
                  color: Color(0xFF0284C7),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Icon(
                Icons.quiz_outlined,
                color: Color(0xFF0284C7),
                size: 16,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.lessonQuizCardBody,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
              height: 1.4,
            ),
          ),
          if (quizId == null) ...[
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
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              key: const ValueKey('lesson-quiz-start-button'),
              onPressed: quizId == null
                  ? null
                  : () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => QuizScreen(
                            quizId: quizId,
                            quizType: QuizType.lesson,
                            quizTitle: l10n.lessonQuizTitle,
                            assessmentApi: widget.assessmentApi,
                            attemptStore: widget.quizAttemptStore,
                            currentUid: widget.quizCurrentUid,
                            monotonicClock: widget.quizMonotonicClock,
                            wallClock: widget.quizWallClock,
                          ),
                        ),
                      );
                    },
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
                  fontSize: 13,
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

  Widget _buildCheckpoint(
    BuildContext context,
    LessonContent content,
    String languageCode,
  ) {
    final checkpoint = content.checkpoint;
    final l10n = AppLocalizations.of(context)!;

    if (checkpoint == null) {
      return const SizedBox.shrink();
    }

    final identifiersReady = _hasCheckpointIdentifiers(content, checkpoint);
    final result = _checkpointResult;
    final failure = _checkpointFailure;
    final canSubmit = _canSubmitCheckpoint(content, checkpoint);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.checkpointTitle,
                style: const TextStyle(
                  fontSize: 9,
                  color: Color(0xFF0284C7),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Icon(
                Icons.help_outline,
                color: Color(0xFF0284C7),
                size: 16,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            checkpoint.question.resolve(languageCode),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          for (final option in checkpoint.options) ...[
            _buildCheckpointOption(option, languageCode),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          if (!identifiersReady) ...[
            Text(
              l10n.checkpointUnavailable,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.orange,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (!_submittingCheckpoint &&
              result == null &&
              failure == null &&
              _selectedOptionId != null &&
              identifiersReady) ...[
            Text(
              l10n.checkpointUnsaved,
              style: const TextStyle(
                fontSize: 10,
                color: Colors.grey,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (_submittingCheckpoint)
            _buildCheckpointActionButton(
              l10n.checkpointSubmitting,
              onPressed: null,
              showProgress: true,
            )
          else if (failure != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
              ),
              child: Text(
                _checkpointErrorMessage(failure, l10n),
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.redAccent,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 8),
            _buildCheckpointActionButton(
              l10n.retry,
              onPressed: canSubmit ? () => _submitCheckpoint(content) : null,
            ),
          ] else if (result != null) ...[
            _buildCheckpointResult(context, result, languageCode),
            if (!result.correct && !result.checkpointPassed) ...[
              const SizedBox(height: 8),
              _buildCheckpointActionButton(
                l10n.checkpointTryAgain,
                onPressed: _resetCheckpointAfterIncorrect,
              ),
            ],
          ] else
            _buildCheckpointActionButton(
              l10n.checkpointSubmit,
              onPressed: canSubmit ? () => _submitCheckpoint(content) : null,
            ),
        ],
      ),
    );
  }

  Widget _buildCheckpointResult(
    BuildContext context,
    assessment.CheckpointAnswerResponse result,
    String languageCode,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final explanation = _resolveCheckpointText(
      result.explanation,
      languageCode,
    );
    final passMessage = result.checkpointPassed
        ? (result.correct
              ? l10n.checkpointPassed
              : l10n.checkpointAlreadyPassed)
        : l10n.checkpointNotPassed;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: (result.correct ? Colors.green : Colors.orange).withValues(
          alpha: 0.12,
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: (result.correct ? Colors.green : Colors.orange).withValues(
            alpha: 0.4,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            result.correct
                ? l10n.checkpointSavedCorrect
                : l10n.checkpointSavedIncorrect,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: result.correct ? Colors.green : Colors.orange,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                result.checkpointPassed
                    ? Icons.check_circle_outline
                    : Icons.radio_button_unchecked,
                size: 14,
                color: result.checkpointPassed ? Colors.green : Colors.grey,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  passMessage,
                  style: TextStyle(
                    fontSize: 11,
                    color: result.checkpointPassed ? Colors.green : Colors.grey,
                  ),
                ),
              ),
            ],
          ),
          if (explanation.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.checkpointExplanation,
              style: const TextStyle(
                fontSize: 10,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              explanation,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.grey,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCheckpointActionButton(
    String label, {
    required VoidCallback? onPressed,
    bool showProgress = false,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 40,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0284C7),
          disabledBackgroundColor: const Color(0xFF0284C7)
              .withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showProgress) ...[
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckpointOption(CheckpointOption option, String languageCode) {
    final isSelected = _selectedOptionId == option.optionId;
    final canChange =
        !_submittingCheckpoint && option.optionId.trim().isNotEmpty;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: canChange ? () => _selectCheckpointOption(option.optionId) : null,
      child: Opacity(
        opacity: canChange ? 1 : 0.6,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF0284C7).withValues(alpha: 0.2)
                : const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF0284C7)
                  : const Color(0xFF1E293B),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF0284C7)
                      : const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  option.optionId.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  option.text.resolve(languageCode),
                  style: TextStyle(
                    fontSize: 12,
                    color: isSelected ? Colors.white : Colors.grey[300],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, Object? error) {
    final l10n = AppLocalizations.of(context)!;
    final failure = error is ContentFailure ? error : null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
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
                  : l10n.lessonCouldNotBeLoaded,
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

  Widget _buildNavItem(
    BuildContext context,
    IconData icon,
    String label,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isSelected ? const Color(0xFF0284C7) : Colors.grey,
            size: 22,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? const Color(0xFF0284C7) : Colors.grey,
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}


/// Resolves a lesson image reference to a bundled Flutter asset path.
/// Supports direct asset paths (`assets/...`), content asset paths (`media/...`),
/// and full URLs that contain a `/media/<file>` segment (e.g. emulator asset URLs).
String? resolveLessonMediaAssetPath(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (trimmed.startsWith('assets/')) return trimmed;
  if (trimmed.startsWith('media/')) return 'assets/$trimmed';
  final idx = trimmed.indexOf('/media/');
  if (idx != -1) {
    final tail = trimmed.substring(idx + 1); // media/...
    if (tail.startsWith('media/')) return 'assets/$tail';
  }
  final uri = Uri.tryParse(trimmed);
  final segs = uri?.pathSegments ?? const <String>[];
  final mediaIndex = segs.indexOf('media');
  if (mediaIndex != -1 && mediaIndex < segs.length - 1) {
    return 'assets/media/${segs.sublist(mediaIndex + 1).join('/')}';
  }
  return null;
}

class _YoutubeLessonPlayer extends StatefulWidget {
  const _YoutubeLessonPlayer({required this.videoId});
  final String videoId;

  @override
  State<_YoutubeLessonPlayer> createState() => _YoutubeLessonPlayerState();
}

class _YoutubeLessonPlayerState extends State<_YoutubeLessonPlayer> {
  late final YoutubePlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: false,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        playsInline: true,
        enableCaption: true,
      ),
    );
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: YoutubePlayer(
          controller: _controller,
          aspectRatio: 16 / 9,
        ),
      ),
    );
  }
}
