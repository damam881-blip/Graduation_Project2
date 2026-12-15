import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import 'core/firebase/firebase_bootstrap.dart';
import 'core/preferences/app_preferences.dart';
import 'features/auth/courses/learning_path_screen.dart';
import 'features/auth/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBootstrap.initialize();

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  static MyAppState of(BuildContext context) =>
      context.findAncestorStateOfType<MyAppState>()!;

  /// Returns the app state when a screen is mounted below [MyApp].
  ///
  /// Widget tests that mount one screen in a bare [MaterialApp] get `null`.
  static MyAppState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<MyAppState>();

  @override
  State<MyApp> createState() => MyAppState();
}

class MyAppState extends State<MyApp> {
  bool isDarkMode = true;
  Locale currentLocale = const Locale('en');
  bool _restoring = true;
  bool _hasSession = false;

  @override
  void initState() {
    super.initState();
    _restoreState();
  }

  Future<void> _restoreState() async {
    final darkMode = await AppPreferences.loadDarkMode();
    final languageCode = await AppPreferences.loadLanguageCode();
    var hasSession = false;

    if (Firebase.apps.isNotEmpty) {
      try {
        hasSession = FirebaseAuth.instance.currentUser != null;
      } catch (_) {
        hasSession = false;
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      isDarkMode = darkMode;
      currentLocale = Locale(languageCode);
      _hasSession = hasSession;
      _restoring = false;
    });
  }

  void toggleTheme() {
    final next = !isDarkMode;

    setState(() {
      isDarkMode = next;
    });

    AppPreferences.saveDarkMode(next);
  }

  void changeLanguage(Locale newLocale) {
    final languageCode = newLocale.languageCode == 'ar' ? 'ar' : 'en';

    setState(() {
      currentLocale = Locale(languageCode);
    });

    AppPreferences.saveLanguageCode(languageCode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Networking Fundamentals',
      debugShowCheckedModeBanner: false,

      // The content and UI ship in English and Arabic.
      supportedLocales: const [Locale('en'), Locale('ar')],

      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      locale: currentLocale,

      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        primaryColor: const Color(0xFF0284C7),
      ),

      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: Colors.white,
        primaryColor: const Color(0xFF0284C7),
      ),

      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,

      home: _restoring
          ? const _StartupScreen()
          : _hasSession
          ? const LearningPathScreen()
          : const WelcomeScreen(),
    );
  }
}

/// Shown only while the stored session and display preferences are restored.
class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF0F172A),
      body: Center(child: CircularProgressIndicator(color: Color(0xFF0284C7))),
    );
  }
}
