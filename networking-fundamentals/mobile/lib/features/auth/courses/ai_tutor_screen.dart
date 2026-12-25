import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../core/api/ai_tutor_api.dart';
import '../../../core/api/api_client.dart';
import '../../../main.dart';
import 'custom_bottom_nav_bar.dart';

class AiTutorScreen extends StatefulWidget {
  const AiTutorScreen({
    super.key,
    this.initialIsCourseContext = false,
    this.lessonTitle,
    this.courseId,
    this.lessonId,
    this.contentVersion = 'content-v1',
    this.api,
  });

  final bool initialIsCourseContext;
  final String? lessonTitle;
  final String? courseId;
  final String? lessonId;
  final String contentVersion;
  final AiTutorApi? api;

  @override
  State<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends State<AiTutorScreen> {
  late final TextEditingController _questionController;
  AiTutorApi? _api;

  bool _checkingAdmin = true;
  bool _isAdmin = false;
  bool _sending = false;

  String? _answer;
  String? _error;
  List<Map<String, dynamic>> _citations = [];

  @override
  void initState() {
    super.initState();
    _questionController = TextEditingController();
    _api = widget.api;
    _checkAdmin();
  }

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  Future<void> _checkAdmin() async {
    var isAdmin = false;

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        final tokenResult = await user.getIdTokenResult(true);
        isAdmin = tokenResult.claims?['role'] == 'admin';
      }
    } catch (_) {
      isAdmin = false;
    }

    if (!mounted) return;

    setState(() {
      _isAdmin = isAdmin;
      _checkingAdmin = false;
    });
  }

  Future<void> _ask() async {
    final question = _questionController.text.trim();

    if (question.isEmpty || _sending) return;

    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    setState(() {
      _sending = true;
      _answer = null;
      _error = null;
      _citations = [];
    });

    try {
      final api = _api ?? AiTutorApi();
      _api = api;
      final result = await api.ask(
        question: question,
        language: isArabic ? 'ar' : 'en',
        contentVersion: widget.contentVersion,
        courseId: widget.courseId,
        lessonId: widget.lessonId,
      );

      if (!mounted) return;

      if (result is ApiSuccess<Map<String, dynamic>>) {
        final data = result.data;
        final answer = data['answerText'];

        if (answer is! String ||
            answer.trim().isEmpty ||
            data['previewOnly'] != true ||
            data['studentFacingEligible'] != false ||
            data['semanticEntailment'] != 'not_performed') {
          setState(() {
            _error = isArabic
                ? 'استجابة غير صالحة من خدمة المعاينة.'
                : 'Invalid response from the preview service.';
          });
        } else {
          final rawCitations = data['citations'];

          setState(() {
            _answer = answer;
            _citations = rawCitations is List
                ? rawCitations
                    .whereType<Map>()
                    .map((item) => Map<String, dynamic>.from(item))
                    .toList()
                : [];
          });
        }
      } else if (result is ApiFailure) {
        setState(() {
          _error = result.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = isArabic
              ? 'تعذر الاتصال بخدمة المدرّب الذكي.'
              : 'Could not connect to the AI tutor service.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'EXPLAIN · CONNECT · UNDERSTAND',
                          style: TextStyle(
                            fontSize: 8,
                            color: Colors.grey,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.yourNetworkingTutor,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    OutlinedButton(
                      onPressed: () => MyApp.maybeOf(context)?.changeLanguage(
                        isArabic ? const Locale('en') : const Locale('ar'),
                      ),
                      child: Text(
                        isArabic ? 'EN' : 'العربية',
                        style: const TextStyle(
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (widget.initialIsCourseContext &&
                    (widget.lessonTitle?.trim().isNotEmpty ?? false))
                  _contextCard(l10n),
                if (_checkingAdmin)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: CircularProgressIndicator(
                        color: Color(0xFF0284C7),
                      ),
                    ),
                  )
                else if (_isAdmin)
                  _buildAdminPreview(isArabic)
                else
                  _buildUnavailable(l10n),
              ],
            ),
          ),
        ),
        bottomNavigationBar: const CustomBottomNavBar(currentIndex: 2),
      ),
    );
  }

  Widget _contextCard(AppLocalizations l10n) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.lessonContextLabel,
            style: const TextStyle(
              color: Color(0xFF38BDF8),
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.lessonTitle!,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminPreview(bool isArabic) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.amber.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DEVELOPMENT PREVIEW ONLY',
                style: TextStyle(
                  color: Colors.amber,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                isArabic
                    ? 'هذه النسخة تجريبية للمشرف فقط، وليست معتمدة للاستخدام مع الطلاب. لم يتم إجراء التحقق الدلالي من الإجابات.'
                    : 'Admin-only experimental version. Answers are not approved for students. Semantic answer validation has not been performed.',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          isArabic ? 'اسأل عن شبكات الحاسوب' : 'Ask about computer networking',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _questionController,
          minLines: 2,
          maxLines: 5,
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: isArabic
                ? 'اكتب سؤالك هنا...'
                : 'Type your networking question...',
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
            filled: true,
            fillColor: const Color(0xFF1E293B),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          onSubmitted: (_) => _ask(),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: _sending ? null : _ask,
            icon: const Icon(Icons.send, size: 16),
            label: Text(
              _sending
                  ? (isArabic ? 'جاري إنشاء الإجابة...' : 'Generating...')
                  : (isArabic ? 'إرسال السؤال' : 'Ask AI Tutor'),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
            ),
          ),
        ),
        if (_sending)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'قد تستغرق الإجابة بعض الوقت بسبب تشغيل النموذج محليًا.'
                        : 'This may take some time because the model runs locally.',
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          _messageCard(_error!, Colors.redAccent),
        ],
        if (_answer != null) ...[
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF0284C7).withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isArabic ? 'إجابة تجريبية' : 'Experimental answer',
                  style: const TextStyle(
                    color: Color(0xFF38BDF8),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  _answer!,
                  textDirection:
                      isArabic ? TextDirection.rtl : TextDirection.ltr,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.6,
                  ),
                ),
                if (_citations.isNotEmpty) ...[
                  const Divider(color: Colors.white24, height: 28),
                  Text(
                    isArabic ? 'المراجع' : 'References',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final citation in _citations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${citation['citationId'] ?? ''} · ${citation['title'] ?? citation['sourceId'] ?? ''}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                          ),
                          if (citation['url'] is String)
                            SelectableText(
                              citation['url'] as String,
                              style: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 10),
                Text(
                  isArabic
                      ? 'تنبيه: هذه الإجابة تجريبية وليست معتمدة للطلاب.'
                      : 'Notice: This answer is experimental and is not approved for students.',
                  style: const TextStyle(
                    color: Colors.amber,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _messageCard(String message, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        message,
        style: TextStyle(color: color, fontSize: 11),
      ),
    );
  }

  Widget _buildUnavailable(AppLocalizations l10n) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B).withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF1E293B)),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.psychology_outlined,
                color: Color(0xFF0284C7),
                size: 36,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.aiTutorUnavailableTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.aiTutorUnavailableBody,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.aiTutorPrivacyNote,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.green,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            l10n.stillAvailableTitle,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.stillAvailableBody,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 11,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}
