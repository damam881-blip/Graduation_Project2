import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../main.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/user_profile.dart';
import 'custom_bottom_nav_bar.dart';
import 'delete_account_screen.dart';
import 'sign_out_screen.dart';

/// Shows the signed-in learner's real account identity and preferences.
///
/// The profile document is owner-readable; only `displayName` and
/// `preferredLanguage` are owner-writable, so every other row is informational.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.repository});

  final ProfileDataSource? repository;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileDataSource _repository;
  late final TextEditingController _nameController;

  UserProfile? _profile;
  ProfileFailure? _failure;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ProfileRepository();
    _nameController = TextEditingController();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });

    try {
      final profile = await _repository.fetch();

      if (!mounted) {
        return;
      }

      setState(() {
        _profile = profile;
        _loading = false;
      });
    } on ProfileFailure catch (failure) {
      if (!mounted) {
        return;
      }

      setState(() {
        _failure = failure;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _failure = const ProfileFailure(
          ProfileFailure.unavailable,
          'Your profile could not be loaded.',
        );
        _loading = false;
      });
    }
  }

  String? get _authEmail {
    try {
      return FirebaseAuth.instance.currentUser?.email;
    } catch (_) {
      return null;
    }
  }

  String? get _authName {
    try {
      final name = FirebaseAuth.instance.currentUser?.displayName?.trim();
      return name == null || name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

  String get _resolvedName =>
      _profile?.displayName ?? _authName ?? _fallbackName();

  String _fallbackName() {
    final l10n = AppLocalizations.of(context);
    return l10n?.learnerLabel ?? 'Learner';
  }

  String get _resolvedEmail {
    final l10n = AppLocalizations.of(context);
    return _profile?.email ?? _authEmail ?? l10n?.noEmailAvailable ?? '';
  }

  String get _initials {
    final name = _resolvedName.trim();

    if (name.isEmpty || name == '?') {
      return '?';
    }

    final parts = name.split(RegExp(r'\s+'));
    final first = parts.first.substring(0, 1);
    final last = parts.length > 1 ? parts.last.substring(0, 1) : '';

    return '$first$last'.toUpperCase();
  }

  String get _currentLanguage =>
      Localizations.localeOf(context).languageCode == 'ar' ? 'ar' : 'en';

  Future<void> _editDisplayName() async {
    final l10n = AppLocalizations.of(context)!;
    final profile = _profile;

    if (profile == null) {
      return;
    }

    _nameController.text = profile.displayName ?? _authName ?? '';

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text(
          l10n.editDisplayName,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: TextField(
          controller: _nameController,
          autofocus: true,
          maxLength: 80,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: l10n.displayName,
            hintStyle: const TextStyle(color: Colors.grey),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _nameController.text.trim()),
            child: Text(l10n.save),
          ),
        ],
      ),
    );

    if (result == null || !mounted) {
      return;
    }

    if (result.isEmpty || result.length > 80) {
      _showMessage(l10n.profileNameInvalid, isError: true);
      return;
    }

    try {
      final updated = await _repository.updateProfile(
        displayName: result,
        preferredLanguage: _currentLanguage,
      );

      try {
        await FirebaseAuth.instance.currentUser?.updateDisplayName(result);
      } catch (_) {
        // The Firestore profile is authoritative for the UI; the Auth claim is
        // refreshed on the next sign-in.
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _profile = updated;
        _failure = null;
      });
      _showMessage(l10n.saved);
    } on ProfileFailure catch (failure) {
      if (!mounted) {
        return;
      }
      _showMessage(l10n.saveFailed(failure.message), isError: true);
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showMessage(l10n.saveFailed(l10n.unexpectedErrorMessage), isError: true);
    }
  }

  Future<void> _toggleLanguage() async {
    final next = _currentLanguage == 'ar' ? 'en' : 'ar';
    MyApp.maybeOf(context)?.changeLanguage(Locale(next));

    final profile = _profile;

    if (profile == null) {
      return;
    }

    try {
      final updated = await _repository.updatePreferredLanguage(next);

      if (!mounted) {
        return;
      }

      setState(() {
        _profile = updated;
      });
    } on ProfileFailure catch (failure) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context)!;
      _showMessage(l10n.saveFailed(failure.message), isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  String _roleLabel(AppLocalizations l10n, String role) =>
      role == 'admin' ? l10n.roleAdmin : l10n.roleStudent;

  String _statusLabel(AppLocalizations l10n, String status) {
    switch (status) {
      case 'disabled':
        return l10n.statusDisabled;
      case 'deleted':
        return l10n.statusDeleted;
      default:
        return l10n.statusActive;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final profile = _profile;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: const Color(0xFF0284C7),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.yourLearningIdentity,
                  style: const TextStyle(
                    fontSize: 8,
                    color: Colors.grey,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.yourLearningIdentityTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF1E293B)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0284C7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: _loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _initials,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        _resolvedName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    if (profile != null) ...[
                                      const SizedBox(width: 6),
                                      IconButton(
                                        onPressed: _editDisplayName,
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 15,
                                          color: Color(0xFF0284C7),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        tooltip: l10n.editDisplayName,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                if (profile != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: profile.isActive
                                          ? Colors.green.withValues(alpha: 0.2)
                                          : Colors.orange.withValues(
                                              alpha: 0.2,
                                            ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '${_roleLabel(l10n, profile.role)} · '
                                      '${_statusLabel(l10n, profile.status)}',
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: profile.isActive
                                            ? Colors.green
                                            : Colors.orange,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _resolvedEmail,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: Color(0xFF0284C7),
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l10n.progressTrackingUnavailable,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (_failure != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.orange.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          color: Colors.orange,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _failure!.isOffline
                                ? l10n.profileOfflineNotice
                                : _failure!.message,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.orange,
                              height: 1.35,
                            ),
                          ),
                        ),
                        TextButton(onPressed: _load, child: Text(l10n.retry)),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),
                Text(
                  l10n.learningPreferences,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),

                _buildSettingItem(
                  Icons.translate,
                  l10n.appLanguage,
                  _currentLanguage == 'ar'
                      ? l10n.languageArabic
                      : l10n.languageEnglish,
                  onTap: _toggleLanguage,
                ),
                _buildSettingItem(
                  Icons.palette_outlined,
                  l10n.appearance,
                  Theme.of(context).brightness == Brightness.dark
                      ? l10n.appearanceDark
                      : l10n.appearanceLight,
                  onTap: () {
                    MyApp.maybeOf(context)?.toggleTheme();
                    setState(() {});
                  },
                ),
                _buildSettingItem(
                  Icons.offline_bolt_outlined,
                  l10n.offlineDirectories,
                  l10n.offlineContentInfo,
                ),

                const SizedBox(height: 20),
                Text(
                  l10n.accountAndSecurity,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                _buildSettingItem(
                  Icons.lock_outline,
                  l10n.changePassword,
                  l10n.changePasswordInfo,
                ),
                _buildSettingItem(
                  Icons.privacy_tip_outlined,
                  l10n.privacyAndData,
                  l10n.privacyInfo,
                ),

                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const SignOutScreen(),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.logout,
                      size: 16,
                      color: Color(0xFF0284C7),
                    ),
                    label: Text(
                      l10n.signOutSecurely,
                      style: const TextStyle(
                        color: Color(0xFF0284C7),
                        fontSize: 13,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF0284C7)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DeleteAccountScreen(),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 16,
                      color: Colors.redAccent,
                    ),
                    label: Text(
                      l10n.deleteAccount,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.redAccent),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavBar(currentIndex: 3),
    );
  }

  Widget _buildSettingItem(
    IconData icon,
    String title,
    String subtitle, {
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B).withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF1E293B)),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF0284C7), size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 12),
          ],
        ),
      ),
    );
  }
}
