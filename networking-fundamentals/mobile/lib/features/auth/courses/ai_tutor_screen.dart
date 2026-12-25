import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../core/api/ai_api.dart';
import '../../../core/api/ai_models.dart';
import '../../../core/api/api_client.dart';
import '../../../main.dart';
import 'ai_chat_session.dart';
import 'custom_bottom_nav_bar.dart';

class _PendingRequest {
  const _PendingRequest({
    required this.text,
    required this.language,
    required this.mode,
    required this.history,
    this.courseId,
    this.lessonId,
  });

  final String text;
  final String language;
  final AiChatMode mode;
  final List<AiHistoryMessage> history;
  final String? courseId;
  final String? lessonId;
}

/// N5-06 AI tutor chat (general or course context).
///
/// Answers and citations come from the trusted backend proxy, which grounds
/// them in approved content. History is session-only in [AiChatSession]; the
/// chat is hidden and in-flight replies are discarded while a quiz is active.
class AiTutorScreen extends StatefulWidget {
  const AiTutorScreen({
    super.key,
    this.initialIsCourseContext = false,
    this.lessonTitle,
    this.courseId,
    this.lessonId,
    this.aiApi,
    this.session,
  });

  final bool initialIsCourseContext;
  final String? lessonTitle;
  final String? courseId;
  final String? lessonId;

  /// Injectable for tests; production uses the real backend client.
  final AiApi? aiApi;
  final AiChatSession? session;

  @override
  State<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends State<AiTutorScreen> {
  late final AiApi _api;
  late final AiChatSession _session;
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _sending = false;
  bool _courseMode = false;
  ApiFailure? _lastError;
  _PendingRequest? _lastRequest;
  int _requestGeneration = 0;
  int _observedRevision = 0;
  bool _observedQuizActive = false;

  bool get _hasCourseContext =>
      widget.initialIsCourseContext &&
      (widget.courseId?.trim().isNotEmpty ?? false);

  bool get _hasLessonContext =>
      widget.initialIsCourseContext &&
      (widget.lessonTitle?.trim().isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    _api = widget.aiApi ?? AiApi();
    _session = widget.session ?? AiChatSession.instance;
    _observedRevision = _session.revision;
    _observedQuizActive = _session.quizActive;
    _courseMode = _hasCourseContext;
    _session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) {
      return;
    }
    final revisionChanged = _session.revision != _observedRevision;
    final quizChanged = _session.quizActive != _observedQuizActive;
    _observedRevision = _session.revision;
    _observedQuizActive = _session.quizActive;

    // A clear, sign-out, or quiz start invalidates any in-flight reply.
    if (revisionChanged || quizChanged) {
      _requestGeneration += 1;
      _sending = false;
      _lastError = null;
      _lastRequest = null;
    }
    if (!_session.quizActive && revisionChanged) {
      _courseMode = _hasCourseContext;
    }
    setState(() {});
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _sending || _session.quizActive) {
      return;
    }
    final language = Localizations.localeOf(context).languageCode == 'ar'
        ? 'ar'
        : 'en';
    final request = _PendingRequest(
      text: text,
      language: language,
      mode: _courseMode ? AiChatMode.course : AiChatMode.general,
      history: _session.historyForRequest(),
      courseId: _courseMode ? widget.courseId : null,
      lessonId: _courseMode ? widget.lessonId : null,
    );
    _inputController.clear();
    await _dispatch(request, addUserMessage: true);
  }

  Future<void> _retry() async {
    final request = _lastRequest;
    if (request == null || _sending || _session.quizActive) {
      return;
    }
    await _dispatch(request, addUserMessage: false);
  }

  Future<void> _dispatch(
    _PendingRequest request, {
    required bool addUserMessage,
  }) async {
    final revision = _session.revision;
    final generation = ++_requestGeneration;
    setState(() {
      _sending = true;
      _lastError = null;
      _lastRequest = request;
    });
    if (addUserMessage) {
      _session.addMessage(
        AiChatMessage(role: AiChatRole.user, text: request.text),
      );
    }
    _scrollToBottom();

    ApiResult<AiChatReply> result;
    try {
      result = await _api.sendMessage(
        question: request.text,
        language: request.language,
        mode: request.mode,
        courseId: request.courseId,
        lessonId: request.lessonId,
        history: request.history,
        sessionId: _session.sessionId,
      );
    } catch (_) {
      result = const ApiFailure(
        'UNEXPECTED_RESPONSE',
        'Unexpected response from the backend.',
        200,
      );
    }

    if (!mounted ||
        generation != _requestGeneration ||
        !_session.isCurrent(revision)) {
      return;
    }

    if (result is ApiSuccess<AiChatReply>) {
      if (result.data.sessionId != null && result.data.sessionId!.isNotEmpty) {
        _session.setSessionId(result.data.sessionId);
      }
      _session.addMessage(
        AiChatMessage(
          role: AiChatRole.assistant,
          text: result.data.answer,
          grounded: result.data.grounded,
          citations: result.data.citations,
          model: result.data.model,
        ),
      );
      setState(() {
        _sending = false;
        _lastError = null;
        _lastRequest = null;
      });
      _scrollToBottom();
    } else if (result is ApiFailure) {
      final failure = result;
      setState(() {
        _sending = false;
        _lastError = failure;
      });
      _scrollToBottom();
    }
  }

  Future<void> _openConversations() async {
    if (_sending || _session.quizActive) return;
    final result = await _api.listSessions();
    if (!mounted) return;
    if (result is ApiFailure) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_errorText(result, AppLocalizations.of(context)!))));
      return;
    }
    final sessions = (result as ApiSuccess<List<AiSessionSummary>>).data;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('Conversations', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                    TextButton(
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        _session.startNewConversation();
                        setState(() { _lastError = null; _lastRequest = null; });
                      },
                      child: const Text('New', style: TextStyle(color: Color(0xFF0284C7))),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (sessions.isEmpty)
                  const Padding(padding: EdgeInsets.all(12), child: Text('No saved conversations yet.', style: TextStyle(color: Colors.grey)))
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: sessions.length,
                      itemBuilder: (ctx, i) {
                        final s = sessions[i];
                        final selected = s.id == _session.sessionId;
                        return ListTile(
                          dense: true,
                          title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: selected ? const Color(0xFF38BDF8) : Colors.white)),
                          subtitle: Text('${s.messageCount} messages', style: const TextStyle(color: Colors.grey, fontSize: 11)),
                          onTap: () async {
                            Navigator.of(ctx).pop();
                            final loaded = await _api.getSession(s.id);
                            if (!mounted) return;
                            if (loaded is ApiFailure) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_errorText(loaded, AppLocalizations.of(context)!))));
                              return;
                            }
                            final data = (loaded as ApiSuccess<({AiSessionSummary session, List<AiStoredMessage> messages})>).data;
                            _session.replaceMessages(
                              data.messages.map((m) => AiChatMessage(role: m.role, text: m.content, grounded: m.grounded ?? true, citations: m.sources, model: m.model)).toList(),
                              sessionId: data.session.id,
                            );
                            setState(() { _lastError = null; _lastRequest = null; });
                          },
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.grey, size: 18),
                            onPressed: () async {
                              final del = await _api.deleteSession(s.id);
                              if (!mounted) return;
                              if (del is ApiFailure) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_errorText(del, AppLocalizations.of(context)!))));
                                return;
                              }
                              if (_session.sessionId == s.id) {
                                _session.startNewConversation();
                              }
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              setState(() {});
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _errorText(ApiFailure failure, AppLocalizations l10n) {
    switch (failure.code) {
      case 'NETWORK_ERROR':
      case 'NETWORK_TIMEOUT':
        return l10n.aiTutorErrorNetwork;
      case 'UNAUTHENTICATED':
      case 'INVALID_TOKEN':
        return l10n.aiTutorErrorAuth;
      case 'STATE_CONFLICT':
        return l10n.aiTutorBlockedBody;
      case 'SERVICE_UNAVAILABLE':
        if (failure.details?['reason'] == 'RATE_LIMITED') {
          return l10n.aiTutorErrorBusy;
        }
        return l10n.aiTutorErrorUnavailable;
      default:
        return l10n.aiTutorErrorGeneric;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final localeCode = isArabic ? 'ar' : 'en';
    final hasLessonTitle = widget.lessonTitle?.trim().isNotEmpty ?? false;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.explainItConnectItUnderstandIt,
                            style: const TextStyle(
                              fontSize: 8,
                              color: Colors.grey,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.aiTutorTitle,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.aiTutorSubtitle,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('ai-tutor-conversations'),
                      tooltip: 'Conversations',
                      onPressed: _openConversations,
                      icon: const Icon(Icons.history, color: Colors.grey),
                    ),
                    OutlinedButton(
                      onPressed: () => MyApp.maybeOf(context)?.changeLanguage(
                        isArabic ? const Locale('en') : const Locale('ar'),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF1E293B)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: Text(
                        isArabic ? 'EN' : 'العربية',
                        style: const TextStyle(
                          color: Color(0xFF0284C7),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_hasLessonContext && hasLessonTitle)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B).withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.bolt,
                              color: Color(0xFF0284C7),
                              size: 14,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.lessonContextLabel,
                              style: const TextStyle(
                                fontSize: 9,
                                color: Color(0xFF0284C7),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.lessonTitle!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_hasCourseContext) _buildModeSwitch(l10n),
              Expanded(child: _buildBody(l10n, localeCode)),
              if (!_session.quizActive) _buildComposer(l10n),
            ],
          ),
        ),
        bottomNavigationBar: const CustomBottomNavBar(currentIndex: 2),
      ),
    );
  }

  Widget _buildModeSwitch(AppLocalizations l10n) {
    Widget chip(AiChatMode mode, String label, String key) {
      final selected = _courseMode == (mode == AiChatMode.course);
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ChoiceChip(
          key: ValueKey(key),
          label: Text(label),
          selected: selected,
          selectedColor: const Color(0xFF0284C7),
          backgroundColor: const Color(0xFF1E293B),
          labelStyle: TextStyle(
            fontSize: 11,
            color: selected ? Colors.white : Colors.grey,
          ),
          onSelected: _sending
              ? null
              : (_) {
                  setState(() {
                    _courseMode = mode == AiChatMode.course;
                    _lastError = null;
                    _lastRequest = null;
                  });
                },
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
      child: Row(
        children: [
          chip(AiChatMode.course, l10n.aiTutorCourseMode, 'ai-mode-course'),
          chip(AiChatMode.general, l10n.aiTutorGeneralMode, 'ai-mode-general'),
        ],
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n, String localeCode) {
    if (_session.quizActive) {
      return Center(
        key: const ValueKey('ai-tutor-quiz-blocked'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF1E293B)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_clock_outlined,
                  color: Color(0xFF0284C7),
                  size: 32,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.aiTutorBlockedTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.aiTutorBlockedBody,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final messages = _session.messages;
    if (messages.isEmpty && !_sending && _lastError == null) {
      return SingleChildScrollView(
        key: const ValueKey('ai-tutor-empty'),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B).withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF1E293B)),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.psychology_outlined,
                      color: Color(0xFF0284C7),
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.aiTutorEmptyTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.aiTutorEmptyBody,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _suggestion(l10n.aiTutorSuggestion1, 'ai-suggestion-1'),
            _suggestion(l10n.aiTutorSuggestion2, 'ai-suggestion-2'),
            _suggestion(l10n.aiTutorSuggestion3, 'ai-suggestion-3'),
          ],
        ),
      );
    }

    return ListView(
      key: const ValueKey('ai-tutor-messages'),
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      children: [
        for (var index = 0; index < messages.length; index++)
          _messageBubble(messages[index], index, l10n, localeCode),
        if (_sending)
          Padding(
            key: const ValueKey('ai-tutor-thinking'),
            padding: const EdgeInsets.symmetric(vertical: 8),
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
                  l10n.aiTutorThinking,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        if (_lastError != null)
          Container(
            key: const ValueKey('ai-tutor-error'),
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorText(_lastError!, l10n),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.redAccent,
                      height: 1.4,
                    ),
                  ),
                ),
                if (_lastRequest != null && !_sending)
                  TextButton(
                    key: const ValueKey('ai-tutor-retry'),
                    onPressed: _retry,
                    child: Text(
                      l10n.aiTutorRetry,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _suggestion(String text, String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton(
        key: ValueKey(key),
        onPressed: _sending ? null : () => _send(text),
        style: OutlinedButton.styleFrom(
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          side: const BorderSide(color: Color(0xFF1E293B)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, color: Colors.white),
        ),
      ),
    );
  }

  Widget _messageBubble(
    AiChatMessage message,
    int index,
    AppLocalizations l10n,
    String localeCode,
  ) {
    final isUser = message.role == AiChatRole.user;
    final bubble = Container(
      key: ValueKey('ai-message-${isUser ? 'user' : 'assistant'}-$index'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxWidth: 560),
      decoration: BoxDecoration(
        color: isUser
            ? const Color(0xFF0284C7).withValues(alpha: 0.25)
            : const Color(0xFF1E293B).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isUser
              ? const Color(0xFF0284C7).withValues(alpha: 0.5)
              : const Color(0xFF1E293B),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isUser ? l10n.aiTutorYou : l10n.aiTutorAssistant,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: isUser ? const Color(0xFF38BDF8) : Colors.grey,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message.text,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.white,
              height: 1.5,
            ),
          ),
          if (!isUser && !message.grounded) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  color: Colors.orange,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.aiTutorNotGrounded,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.orange,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (!isUser && message.citations.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.aiTutorSources,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 4),
            for (final citation in message.citations)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.menu_book_outlined,
                      color: Color(0xFF0284C7),
                      size: 13,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        citation.displayLabel(),
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF7DD3FC),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: bubble,
    );
  }

  Widget _buildComposer(AppLocalizations l10n) {
    final hasMessages = _session.messages.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        border: Border(top: BorderSide(color: Color(0xFF1E293B))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasMessages)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: const ValueKey('ai-tutor-clear'),
                onPressed: _sending
                    ? null
                    : () {
                        _session.clear();
                      },
                child: Text(
                  l10n.aiTutorClear,
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('ai-tutor-input'),
                  controller: _inputController,
                  enabled: !_sending,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _sending ? null : _send,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: l10n.aiTutorInputHint,
                    hintStyle: const TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                    counterText: '',
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 44,
                child: ElevatedButton(
                  key: const ValueKey('ai-tutor-send'),
                  onPressed: _sending ? null : () => _send(_inputController.text),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    disabledBackgroundColor: const Color(0xFF0284C7)
                        .withValues(alpha: 0.4),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    l10n.aiTutorSend,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.aiTutorPrivacyUpdated,
            style: const TextStyle(fontSize: 9, color: Colors.grey, height: 1.4),
          ),
        ],
      ),
    );
  }
}
