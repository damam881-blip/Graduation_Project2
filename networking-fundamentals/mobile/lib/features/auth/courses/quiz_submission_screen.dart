import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'quiz_result_screen.dart';
import 'ai_tutor_quiz_restriction_screen.dart';

class QuizSubmissionScreen extends StatefulWidget {
  const QuizSubmissionScreen({super.key});

  @override
  State<QuizSubmissionScreen> createState() => _QuizSubmissionScreenState();
}

class _QuizSubmissionScreenState extends State<QuizSubmissionScreen> {
  final List<Map<String, dynamic>> reviewQuestions = [
    {
      'num': 'QUESTION 01',
      'question': 'Which subnet mask corresponds to a /24 prefix?',
      'userAnswer': '255.255.255.0',
      'isCorrect': true,
    },
    {
      'num': 'QUESTION 02',
      'question': 'Which subnet mask corresponds to a /25 prefix?',
      'userAnswer': '255.255.255.128',
      'isCorrect': true,
    },
    {
      'num': 'QUESTION 03',
      'question': 'Which subnet mask corresponds to a /26 prefix?',
      'userAnswer': '255.255.255.192',
      'isCorrect': true,
    },
    {
      'num': 'QUESTION 04',
      'question': 'A /30 subnet provides 6 usable host addresses.',
      'userAnswer': 'True',
      'isCorrect': false,
    },
    {
      'num': 'QUESTION 05',
      'question': 'How many usable host addresses are in a /28 subnet?',
      'userAnswer': '14',
      'isCorrect': true,
    },
    {
      'num': 'QUESTION 06',
      'question': 'Which IP class is reserved for multicast traffic?',
      'userAnswer': 'Class D',
      'isCorrect': true,
    },
    {
      'num': 'QUESTION 07',
      'question': 'What is the default subnet mask for a Class C network?',
      'userAnswer': '255.255.255.0',
      'isCorrect': true,
    },
    {
      'num': 'QUESTION 08',
      'question': 'Which protocol is used to assign IP addresses dynamically?',
      'userAnswer': 'DHCP',
      'isCorrect': true,
    },
    {
      'num': 'QUESTION 09',
      'question': 'What layer of the OSI model does a router operate at?',
      'userAnswer': 'Layer 3 (Network)',
      'isCorrect': true,
    },
    {
      'num': 'QUESTION 10',
      'question': 'A /30 provides 2 usable hosts.',
      'userAnswer': 'False',
      'isCorrect': false,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.courseAllLessonsComplete, style: const TextStyle(fontSize: 8, color: Colors.grey, letterSpacing: 0.5)),
                          Text(l10n.ipv4Assessment, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF1E293B)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text('العربية', style: TextStyle(color: Color(0xFF0284C7), fontSize: 11)),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.readyToSubmitAnswers, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        Text('10 / 10', style: const TextStyle(fontSize: 12, color: Color(0xFF0284C7), fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(l10n.allAnswersSaved, style: const TextStyle(fontSize: 11, color: Colors.green)),
                    const SizedBox(height: 4),
                    Text(l10n.lastSyncedSafe, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    const SizedBox(height: 12),

                    ...List.generate(reviewQuestions.length, (index) {
                      final q = reviewQuestions[index];
                      final isCorrect = q['isCorrect'] as bool;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B).withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isCorrect ? Colors.green.withValues(alpha: 0.3) : Colors.red.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                q['num'] as String,
                                style: TextStyle(fontSize: 9, color: isCorrect ? Colors.green : Colors.red, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(q['question'] as String, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text('${l10n.yourAnswer} ', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                        Text(q['userAnswer'] as String, style: TextStyle(fontSize: 10, color: isCorrect ? Colors.green : Colors.red)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                isCorrect ? Icons.check_circle_outline : Icons.cancel_outlined,
                                color: isCorrect ? Colors.green : Colors.red,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.readyToSubmitAnswers, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber)),
                                const SizedBox(height: 2),
                                Text(l10n.attemptFinalScoreUnlocks, style: const TextStyle(fontSize: 11, color: Colors.grey, height: 1.3)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (context) => const QuizResultScreen()),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFF1E293B)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: Text(l10n.continueReviewing, style: const TextStyle(fontSize: 13, color: Colors.white)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (context) => const QuizResultScreen()),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0284C7),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: Text(l10n.submitQuiz, style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),
                    Center(child: Text(l10n.aiTutorUnavailableDuringQuiz, style: const TextStyle(fontSize: 9, color: Colors.grey))),

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                border: Border(top: BorderSide(color: Color(0xFF1E293B))),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNavItem(Icons.menu_book, l10n.navLearn, true),
                  _buildNavItem(Icons.grid_view_outlined, l10n.navTools, false),
                  _buildNavItem(Icons.psychology_outlined, l10n.navAiTutor, false, () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const AiTutorQuizRestrictionScreen()),
                    );
                  }),
                  _buildNavItem(Icons.person_outline, l10n.navProfile, false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool isSelected, [VoidCallback? onTap]) {
    final item = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: isSelected ? const Color(0xFF0284C7) : Colors.grey, size: 22),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: isSelected ? const Color(0xFF0284C7) : Colors.grey, fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
      ],
    );

    if (onTap == null) {
      return item;
    }

    return GestureDetector(onTap: onTap, child: item);
  }
}
