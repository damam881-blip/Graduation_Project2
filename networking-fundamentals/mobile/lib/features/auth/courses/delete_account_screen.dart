import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../core/api/account_api.dart';
import '../../../core/api/api_client.dart';
import '../session_cleanup.dart';
import '../welcome_screen.dart';

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  bool isConfirmedChecked = false;
  bool _isDeleting = false;
  final TextEditingController deleteController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  @override
  void dispose() {
    deleteController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Future<void> _finishDeletion({required bool alreadyDeleted}) async {
    final cleared = await SessionCleanup.signOutAndClear();

    if (!mounted) return;

    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cleared
              ? (alreadyDeleted
                    ? l10n.accountAlreadyDeleted
                    : l10n.accountDeleted)
              : l10n.accountDeletedLocalCleanupFailed,
        ),
        backgroundColor: cleared ? Colors.green : Colors.orange,
        duration: const Duration(seconds: 6),
      ),
    );

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const WelcomeScreen()),
      (route) => false,
    );
  }

  String? get _accountEmail {
    try {
      return FirebaseAuth.instance.currentUser?.email;
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteAccount() async {
    if (_isDeleting) return;

    final l10n = AppLocalizations.of(context)!;

    if (passwordController.text.isEmpty) {
      _showError(l10n.enterPasswordToContinue);
      return;
    }

    if (deleteController.text.trim() != 'DELETE') {
      _showError(l10n.typeDeleteToConfirmError);
      return;
    }

    if (!isConfirmedChecked) {
      _showError(l10n.pleaseConfirmPermanent);
      return;
    }

    setState(() {
      _isDeleting = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null || user.email == null) {
        _showError(l10n.noSignedInAccount);
        return;
      }

      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: passwordController.text,
      );
      await user.reauthenticateWithCredential(credential);

      if (!mounted) return;

      final result = await AccountApi.deleteAccount();

      if (!mounted) return;

      if (result is ApiFailure) {
        if (result.status == 401 || result.status == 403) {
          await _finishDeletion(alreadyDeleted: true);
        } else if (result.isRetryable) {
          _showError(l10n.deletionTemporarilyUnavailable(result.message));
        } else {
          _showError(result.message);
        }
        return;
      }

      await _finishDeletion(alreadyDeleted: false);
    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
        case 'invalid-login-credentials':
          message = l10n.passwordIncorrect;
          break;
        case 'user-mismatch':
          message = l10n.accountNoLongerMatches;
          break;
        case 'requires-recent-login':
          message = l10n.signInAgainBeforeDelete;
          break;
        case 'too-many-requests':
          message = l10n.tooManyAttempts;
          break;
        case 'network-request-failed':
          message = l10n.cannotConnectEmulator;
          break;
        default:
          message = e.message ?? l10n.reauthenticationFailed;
      }

      _showError(message);
    } catch (e) {
      _showError(l10n.unexpectedError('$e'));
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    l10n.permanentAccountShutdown,
                    style: const TextStyle(
                      fontSize: 9,
                      color: Colors.grey,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.deleteYourAccount,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.redAccent.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.redAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.deletionWarning,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.redAccent,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B).withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF1E293B)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.accountToBeDeleted,
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _accountEmail ?? l10n.noEmailAvailable,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.deletionScopeSummary,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              Text(
                l10n.confirmYourPassword,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: passwordController,
                obscureText: true,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: l10n.enterAccountPassword,
                  hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),

              const SizedBox(height: 12),
              Text(
                l10n.typeDeleteToConfirm,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: deleteController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: l10n.typeDelete,
                  hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),

              const SizedBox(height: 12),
              Row(
                children: [
                  Checkbox(
                    value: isConfirmedChecked,
                    onChanged: (val) {
                      setState(() {
                        isConfirmedChecked = val ?? false;
                      });
                    },
                    activeColor: Colors.redAccent,
                  ),
                  Expanded(
                    child: Text(
                      l10n.understandPermanent,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: _isDeleting ? null : _deleteAccount,
                  icon: _isDeleting
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.warning,
                          size: 16,
                          color: Colors.white,
                        ),
                  label: Text(
                    _isDeleting
                        ? l10n.deletingAccount
                        : l10n.permanentlyDeleteAccount,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent.withValues(alpha: 0.8),
                    disabledBackgroundColor: Colors.redAccent.withValues(
                      alpha: 0.4,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF1E293B)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    l10n.keepMyAccount,
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
