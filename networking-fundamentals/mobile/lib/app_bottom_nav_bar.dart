import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  const AppBottomNavBar({super.key, required this.currentIndex});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: (index) {
        if (index == 0) {
        } else if (index == 1) {
        } else if (index == 2) {
        } else if (index == 3) {
        }
      },
      backgroundColor: const Color(0xFF0F172A),
      type: BottomNavigationBarType.fixed,
      selectedItemColor: const Color(0xFF0284C7),
      unselectedItemColor: Colors.grey,
      items: [
        BottomNavigationBarItem(icon: const Icon(Icons.menu_book), label: l10n.navLearn),
        BottomNavigationBarItem(icon: const Icon(Icons.build), label: l10n.navTools),
        BottomNavigationBarItem(icon: const Icon(Icons.smart_toy), label: l10n.navAiTutor),
        BottomNavigationBarItem(icon: const Icon(Icons.person), label: l10n.navProfile),
      ],
    );
  }
}
