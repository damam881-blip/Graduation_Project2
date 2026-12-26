import 'package:flutter/material.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

/// Formats a server timestamp for compact progress labels in device time.
String formatProgressTimestamp(DateTime value) {
  final local = value.toLocal();
  String two(int part) => part.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// Server-returned course progress status label, never a client invention.
String courseProgressStatusLabel(
  AppLocalizations l10n,
  String status,
) {
  switch (status) {
    case 'completed':
      return l10n.progressStatusCompleted;
    case 'inProgress':
      return l10n.progressStatusInProgress;
    case 'unlocked':
      return l10n.openBadge;
    case 'locked':
    default:
      return l10n.lockedBadge;
  }
}

/// Summarizes the authenticated student's server progress projection.
class ProgressSummaryCard extends StatelessWidget {
  const ProgressSummaryCard({super.key, required this.progress});

  final StudentProgressResponse progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final completedLessons = progress.lessons
        .where((lesson) => lesson.isCompleted)
        .length;
    final passedQuizzes = progress.quizzes
        .where((quiz) => quiz.passedAt != null)
        .length;
    final cooldowns = progress.quizzes
        .where((quiz) => quiz.cooldownUntil != null)
        .toList(growable: false);

    return Container(
      key: const ValueKey('progress-summary-card'),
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.progressCompletedLessonsCount(completedLessons),
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.progressPassedQuizzesCount(passedQuizzes),
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),
            ],
          ),
          for (final quiz in cooldowns) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.hourglass_bottom_outlined,
                  color: Colors.orange,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.progressQuizCooldownUntil(
                      formatProgressTimestamp(quiz.cooldownUntil!),
                    ),
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.orange,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact error state for the progress projection with an explicit retry.
class ProgressErrorCard extends StatelessWidget {
  const ProgressErrorCard({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      key: const ValueKey('progress-error-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            color: Colors.redAccent,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.progressUnavailable,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.redAccent,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const ValueKey('progress-retry-button'),
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF0284C7),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            child: Text(
              l10n.retry,
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty state when the server projection has no entries yet.
class ProgressEmptyCard extends StatelessWidget {
  const ProgressEmptyCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      key: const ValueKey('progress-empty-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.insights_outlined,
            color: Colors.grey,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.progressEmpty,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact loading indicator used while progress is loading.
class ProgressLoadingCard extends StatelessWidget {
  const ProgressLoadingCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      key: const ValueKey('progress-loading-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFF0284C7),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            l10n.progressLoading,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
