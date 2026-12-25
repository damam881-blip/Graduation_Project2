import 'package:firebase_auth/firebase_auth.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../main.dart';
import '../../content/data/content_repository.dart';
import '../../content/domain/content_models.dart';
import '../login_screen.dart';
import 'ai_tutor_screen.dart';
import 'assessment_unavailable_screen.dart';
import 'learning_path_screen.dart';
import 'profile_screen.dart';
import 'subnet_calculator_screen.dart';

/// Reads one lesson of the active content version and renders its sections.
///
/// Section kinds follow the content schema: `text`, `example`, `image` and
/// `video`. A video section renders its documented fallback text because the
/// MVP ships no video player. Checkpoint answer keys never reach the client, so
/// the checkpoint is an honest preview and graded checking is not simulated.
/// Approved lessons are also persisted locally by [ContentRepository], which
/// lets an opened lesson survive an app restart or a lost connection.
class LessonReaderScreen extends StatefulWidget {
  const LessonReaderScreen({
    super.key,
    required this.course,
    required this.lesson,
    this.repository,
  });

  final CourseSummary course;
  final LessonSummary lesson;
  final ContentRepository? repository;

  @override
  State<LessonReaderScreen> createState() => _LessonReaderScreenState();
}

class _LessonReaderScreenState extends State<LessonReaderScreen> {
  late final ContentRepository _repository;

  late Future<LessonContent> _content;
  String? _selectedOptionId;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ContentRepository();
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
              _buildBottomBar(context),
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
        final imageUrl = section.imageUrl ?? '';
        final isSvg =
            Uri.tryParse(imageUrl)?.path.toLowerCase().endsWith('.svg') ??
            false;
        final imageUri = Uri.tryParse(imageUrl);
        final isLocalFile = imageUri?.scheme == 'file';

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
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(14),
                ),
                child: SizedBox(
                  height: 160,
                  width: double.infinity,
                  child: isSvg
                      ? isLocalFile
                            ? SvgPicture.file(
                                File.fromUri(imageUri!),
                                fit: BoxFit.contain,
                                placeholderBuilder: (context) => const Center(
                                  child: CircularProgressIndicator(
                                    color: Color(0xFF0284C7),
                                    strokeWidth: 2,
                                  ),
                                ),
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildImageFallback(alt),
                              )
                            : SvgPicture.network(
                                imageUrl,
                                fit: BoxFit.contain,
                                placeholderBuilder: (context) => const Center(
                                  child: CircularProgressIndicator(
                                    color: Color(0xFF0284C7),
                                    strokeWidth: 2,
                                  ),
                                ),
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildImageFallback(alt),
                              )
                      : isLocalFile
                      ? Image.file(
                          File.fromUri(imageUri!),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildImageFallback(alt),
                        )
                      : Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) {
                              return child;
                            }

                            return const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF0284C7),
                                strokeWidth: 2,
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) =>
                              _buildImageFallback(alt),
                        ),
                ),
              ),
              if (section.caption != null && !section.caption!.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    section.caption!.resolve(languageCode),
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ),
            ],
          ),
        );

      case LessonSectionType.video:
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
                  const Icon(
                    Icons.play_circle_outline,
                    color: Color(0xFF0284C7),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.videoLesson,
                    style: const TextStyle(
                      fontSize: 9,
                      color: Color(0xFF0284C7),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                section.videoFallback?.resolve(languageCode) ??
                    section.text.resolve(languageCode),
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  height: 1.5,
                ),
              ),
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
                lessonTitle: l10n.aiTutorLessonContext(
                  widget.course.title.resolve(languageCode),
                  content.order,
                  content.title.resolve(languageCode),
                ),
                courseId: widget.course.courseId,
                lessonId: content.lessonId,
                contentVersion: content.contentVersion,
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
                l10n.checkpointPreview,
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
          SizedBox(
            width: double.infinity,
            height: 40,
            child: ElevatedButton(
              onPressed: _openAssessment,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                l10n.viewAssessmentStatus,
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              l10n.checkpointPreviewNotice,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckpointOption(CheckpointOption option, String languageCode) {
    final isSelected = _selectedOptionId == option.optionId;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        setState(() {
          _selectedOptionId = option.optionId;
        });
      },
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
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        border: Border(top: BorderSide(color: Color(0xFF1E293B))),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton(
          onPressed: _openAssessment,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0284C7),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            l10n.viewAssessmentStatus,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  /// Signed-in learners see the honest assessment status; guests are asked to
  /// sign in first, so the existing guest gate stays intact.
  void _openAssessment() {
    bool signedIn;

    try {
      signedIn = FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      signedIn = false;
    }

    if (signedIn) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AssessmentUnavailableScreen(
            courseTitle: widget.course.title.resolve(
              Localizations.localeOf(context).languageCode,
            ),
          ),
        ),
      );
      return;
    }

    final l10n = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text(
          l10n.accessRestricted,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Text(
          '${l10n.guestsCannotTakeAssessments} '
          '${l10n.pleaseLogInOrCreateAccount}',
          style: const TextStyle(color: Colors.grey, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              l10n.cancel,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
            ),
            child: Text(
              l10n.logIn,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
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
