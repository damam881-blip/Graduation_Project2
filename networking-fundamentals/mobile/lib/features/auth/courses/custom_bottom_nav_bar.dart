import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'subnet_calculator_screen.dart';
import 'ai_tutor_screen.dart';
import 'ai_tutor_quiz_restriction_screen.dart';
import 'profile_screen.dart';
import 'learning_path_screen.dart';

class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final bool isAssessmentActive;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    this.isAssessmentActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        border: Border(top: BorderSide(color: Color(0xFF1E293B))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavItem(context, Icons.menu_book, l10n.navLearn, currentIndex == 0, () {
            if (currentIndex != 0) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LearningPathScreen()),
              );
            }
          }),

          _buildNavItem(context, Icons.grid_view_outlined, l10n.navTools, currentIndex == 1, () {
            if (currentIndex != 1) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const SubnetCalculatorScreen()),
              );
            }
          }),

          _buildNavItem(context, Icons.psychology_outlined, l10n.navAiTutor, currentIndex == 2, () {
            if (currentIndex != 2) {
              if (isAssessmentActive) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AiTutorQuizRestrictionScreen()),
                );
              } else {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const AiTutorScreen()),
                );
              }
            }
          }),

          _buildNavItem(context, Icons.person_outline, l10n.navProfile, currentIndex == 3, () {
            if (currentIndex != 3) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const ProfileScreen()),
              );
            }
          }),
        ],
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, IconData icon, String label, bool isSelected, VoidCallback onTap) {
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
