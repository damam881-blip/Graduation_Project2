import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../core/api/assessment_models.dart';

/// Displays the server-authoritative [FinishQuizResponse] returned by
/// `finishQuiz`.
///
/// Every score, pass/fail flag, timestamp, answer key, and explanation below is
/// rendered directly from the terminal response. This screen never grades an
/// attempt, infers pass/fail from the percentage, or calls the assessment API.
class QuizResultScreen extends StatelessWidget {
  const QuizResultScreen({
    super.key,
    required this.response,
    this.quizTitle,
    this.onBack,
  });

  final FinishQuizResponse response;
  final String? quizTitle;

  /// Called when the learner leaves the result. Defaults to popping the route.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final languageCode = Localizations.localeOf(context).languageCode;
    final isArabic = languageCode == 'ar';
    final expired = response.status == 'expired';
    final handleBack = onBack ?? () => Navigator.of(context).maybePop();

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    IconButton(
                      key: const ValueKey('quiz-back-button'),
                      onPressed: handleBack,
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.quizResultTitle,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          if (quizTitle != null && quizTitle!.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                quizTitle!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: const ValueKey('quiz-result-scroll-view'),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTerminalSummary(l10n, expired),
                      const SizedBox(height: 16),
                      _buildScoreCard(context, l10n, languageCode),
                      const SizedBox(height: 24),
                      Text(
                        l10n.quizResultReviewTitle,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (response.review.isEmpty)
                        _buildEmptyReview(l10n)
                      else
                        for (var i = 0; i < response.review.length; i++) ...[
                          _buildReviewItem(
                            l10n,
                            languageCode,
                            i,
                            response.review[i],
                          ),
                          if (i < response.review.length - 1)
                            const SizedBox(height: 12),
                        ],
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton(
                          key: const ValueKey('quiz-result-back-button'),
                          onPressed: handleBack,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            l10n.quizBack,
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
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTerminalSummary(AppLocalizations l10n, bool expired) {
    final accent = expired ? Colors.orange : const Color(0xFF0284C7);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            expired ? Icons.timer_off_outlined : Icons.check_circle_outline,
            color: expired ? Colors.orange : const Color(0xFF7DD3FC),
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expired
                      ? l10n.quizTerminalExpiredTitle
                      : l10n.quizTerminalTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  expired
                      ? l10n.quizTerminalExpiredBody
                      : l10n.quizTerminalBody,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreCard(
    BuildContext context,
    AppLocalizations l10n,
    String languageCode,
  ) {
    final passed = response.passed;
    final statusColor = passed ? Colors.green : Colors.redAccent;
    final finalizedAt = response.finalizedAt.toLocal();
    final material = MaterialLocalizations.of(context);
    final dateText = material.formatMediumDate(finalizedAt);
    final timeText = material.formatTimeOfDay(
      TimeOfDay.fromDateTime(finalizedAt),
    );

    return Container(
      key: const ValueKey('quiz-result-score-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            l10n.quizResultScoreLabel,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${response.scorePercent}%',
            key: const ValueKey('quiz-result-score-percent'),
            style: const TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.quizResultCorrectCount(
              response.correctCount,
              response.questionCount,
            ),
            key: const ValueKey('quiz-result-correct-count'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('quiz-result-pass-fail-badge'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: statusColor.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  passed ? Icons.check_circle_outline : Icons.cancel_outlined,
                  color: statusColor,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  passed ? l10n.quizResultPassed : l10n.quizResultFailed,
                  key: const ValueKey('quiz-result-pass-fail-text'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.schedule_outlined,
                color: Colors.grey,
                size: 14,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${l10n.quizResultFinalizedAt}: $dateText · $timeText',
                  key: const ValueKey('quiz-result-finalized-at'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyReview(AppLocalizations l10n) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Text(
        l10n.quizResultNoReview,
        style: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.4),
      ),
    );
  }

  Widget _buildReviewItem(
    AppLocalizations l10n,
    String languageCode,
    int index,
    ReviewItem item,
  ) {
    final statusColor = item.isCorrect ? Colors.green : Colors.redAccent;
    final selected = item.selectedOptionId?.trim();
    final selectedLabel = selected == null || selected.isEmpty
        ? l10n.quizResultNoAnswer
        : selected;
    final explanation = _resolveText(item.explanation, languageCode);
    final explanationText = explanation.isEmpty
        ? l10n.quizResultNoExplanation
        : explanation;

    return Container(
      key: ValueKey('quiz-result-review-$index'),
      width: double.infinity,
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
            children: [
              Expanded(
                child: Text(
                  l10n.quizResultQuestionLabel(index + 1),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                key: ValueKey('quiz-result-review-status-$index'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.isCorrect
                      ? l10n.quizResultCorrect
                      : l10n.quizResultIncorrect,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            item.questionId,
            style: const TextStyle(fontSize: 10, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          _buildAnswerRow(
            key: ValueKey('quiz-result-selected-answer-$index'),
            label: l10n.quizResultYourAnswer,
            value: selectedLabel,
            icon: item.isCorrect
                ? Icons.check_circle_outline
                : Icons.highlight_off,
            color: statusColor,
          ),
          const SizedBox(height: 8),
          _buildAnswerRow(
            key: ValueKey('quiz-result-correct-answer-$index'),
            label: l10n.quizResultCorrectAnswer,
            value: item.correctOptionId,
            icon: Icons.check_circle_outline,
            color: Colors.green,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.quizResultExplanation,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            explanationText,
            key: ValueKey('quiz-result-explanation-$index'),
            style: const TextStyle(
              fontSize: 12,
              color: Colors.white,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerRow({
    required Key key,
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _resolveText(LocalizedText text, String languageCode) {
    final preferred = languageCode == 'ar' ? text.ar.trim() : text.en.trim();
    if (preferred.isNotEmpty) {
      return preferred;
    }
    final fallback = languageCode == 'ar' ? text.en.trim() : text.ar.trim();
    return fallback;
  }
}
