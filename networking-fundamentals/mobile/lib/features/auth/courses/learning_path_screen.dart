import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'courses_catalog_screen.dart';
import 'custom_bottom_nav_bar.dart';

class LearningPathScreen extends StatefulWidget {
  const LearningPathScreen({super.key});

  @override
  State<LearningPathScreen> createState() => _LearningPathScreenState();
}

class _LearningPathScreenState extends State<LearningPathScreen> {
  // Mock data for the 6 courses, localized at build time.
  List<Map<String, dynamic>> _buildCourses(AppLocalizations l10n) => [
    {
      'number': '01 / 06',
      'title': l10n.lpCourse1Title,
      'details': l10n.lpDetails(4, 25),
      'statusText': l10n.lpStatusComplete(100, 90),
      'badge': l10n.badgeCompleted,
      'isCompleted': true,
      'isUnlocked': true,
      'progressValue': 1.0,
    },
    {
      'number': '02 / 06',
      'title': l10n.lpCourse2Title,
      'details': l10n.lpDetails(5, 35),
      'statusText': l10n.lpStatusComplete(100, 80),
      'badge': l10n.badgeCompleted,
      'isCompleted': true,
      'isUnlocked': true,
      'progressValue': 1.0,
    },
    {
      'number': '03 / 06',
      'title': l10n.lpCourse3Title,
      'details': l10n.lpDetails(5, 40),
      'statusText': l10n.lpStatusInProgress(2, 5, 40),
      'badge': l10n.badgeInProgress,
      'isCompleted': false,
      'isUnlocked': true,
      'progressValue': 0.4,
    },
    {
      'number': '04 / 06',
      'title': l10n.lpCourse4Title,
      'details': l10n.lpDetails(5, 35),
      'statusText': l10n.lpStatusLocked('03'),
      'badge': l10n.badgeLocked,
      'isCompleted': false,
      'isUnlocked': false,
      'progressValue': 0.0,
    },
    {
      'number': '05 / 06',
      'title': l10n.lpCourse5Title,
      'details': l10n.lpDetails(4, 30),
      'statusText': l10n.lpStatusLocked('04'),
      'badge': l10n.badgeLocked,
      'isCompleted': false,
      'isUnlocked': false,
      'progressValue': 0.0,
    },
    {
      'number': '06 / 06',
      'title': l10n.lpCourse6Title,
      'details': l10n.lpDetails(4, 30),
      'statusText': l10n.lpStatusLocked('05'),
      'badge': l10n.badgeLocked,
      'isCompleted': false,
      'isUnlocked': false,
      'progressValue': 0.0,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final courses = _buildCourses(l10n);
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.account_tree_outlined, color: Color(0xFF0284C7), size: 18),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.welcomeBackSara, style: const TextStyle(fontSize: 9, color: Colors.grey, letterSpacing: 0.5)),
                          Text(l10n.yourLearningPath, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF1E293B)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text('العربية', style: TextStyle(color: Color(0xFF0284C7), fontSize: 12)),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B).withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(l10n.continueLearning, style: const TextStyle(fontSize: 9, color: Color(0xFF0284C7), fontWeight: FontWeight.bold)),
                        ),
                        const Icon(Icons.local_fire_department, color: Color(0xFF0284C7), size: 18),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.lpCourse3Title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.lpNextLesson,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 40,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const CoursesCatalogScreen()),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.arrow_forward, size: 16, color: Colors.white),
                            const SizedBox(width: 8),
                            Text(l10n.resumeLesson, style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              Text(l10n.sixStepsStrongerFoundation, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 8),

              Expanded(
                child: ListView.builder(
                  itemCount: courses.length,
                  itemBuilder: (context, index) {
                    final course = courses[index];
                    final bool isUnlocked = course['isUnlocked'];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B).withValues(alpha: isUnlocked ? 0.5 : 0.25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isUnlocked ? const Color(0xFF0284C7).withValues(alpha: 0.3) : const Color(0xFF1E293B),
                        ),
                      ),
                      child: InkWell(
                        onTap: isUnlocked ? () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const CoursesCatalogScreen()),
                          );
                        } : null,
                        borderRadius: BorderRadius.circular(12),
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
                                        isUnlocked ? Icons.account_tree_outlined : Icons.lock_outline,
                                        color: isUnlocked ? const Color(0xFF0284C7) : Colors.grey,
                                        size: 14,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        course['number'],
                                        style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: course['isCompleted'] == true
                                          ? Colors.green.withValues(alpha: 0.2)
                                          : (isUnlocked ? const Color(0xFF0284C7).withValues(alpha: 0.2) : Colors.grey.withValues(alpha: 0.1)),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      course['badge'],
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: course['isCompleted'] == true
                                            ? Colors.green
                                            : (isUnlocked ? const Color(0xFF0284C7) : Colors.grey),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                course['title'],
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isUnlocked ? Colors.white : Colors.grey[300],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                course['details'],
                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: course['progressValue'],
                                  backgroundColor: const Color(0xFF0F172A),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    course['isCompleted'] == true ? Colors.green : const Color(0xFF0284C7),
                                  ),
                                  minHeight: 4,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                course['statusText'],
                                style: TextStyle(
                                  fontSize: 10,
                                  color: course['isCompleted'] == true ? Colors.green : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavBar(currentIndex: 0),
    );
  }
}
