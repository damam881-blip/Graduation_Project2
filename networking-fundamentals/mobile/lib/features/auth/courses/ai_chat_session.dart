import 'package:flutter/foundation.dart';

import '../../../core/api/ai_models.dart';

/// One message in the AI tutor conversation.
class AiChatMessage {
  const AiChatMessage({
    required this.role,
    required this.text,
    this.grounded = true,
    this.citations = const [],
    this.model,
  });

  final AiChatRole role;
  final String text;
  final bool grounded;
  final List<AiCitation> citations;
  final String? model;
}

/// AI chat state for the current signed-in app session.
///
/// The visible conversation is kept in memory for responsiveness, while the
/// backend persists conversations in local SQLite through the trusted proxy.
/// Sign-out clears the in-memory state.
class AiChatSession extends ChangeNotifier {
  AiChatSession();

  static final AiChatSession instance = AiChatSession();

  final List<AiChatMessage> _messages = [];
  int _revision = 0;
  int _quizDepth = 0;
  String? _sessionId;

  List<AiChatMessage> get messages => List.unmodifiable(_messages);
  String? get sessionId => _sessionId;

  /// Monotonic token used to discard replies that arrive after a clear or
  /// after a quiz starts.
  int get revision => _revision;

  bool get quizActive => _quizDepth > 0;

  bool isCurrent(int revision) => _revision == revision && !quizActive;

  void addMessage(AiChatMessage message) {
    _messages.add(message);
    notifyListeners();
  }

  void setSessionId(String? id) {
    _sessionId = id;
  }

  void replaceMessages(List<AiChatMessage> messages, {String? sessionId}) {
    _messages
      ..clear()
      ..addAll(messages);
    _sessionId = sessionId;
    _revision += 1;
    notifyListeners();
  }

  /// Marks a quiz as active, cancels in-flight replies, and hides chat.
  void enterQuiz() {
    _quizDepth += 1;
    _revision += 1;
    notifyListeners();
  }

  /// Releases one quiz-active hold.
  void exitQuiz() {
    if (_quizDepth == 0) {
      return;
    }
    _quizDepth -= 1;
    notifyListeners();
  }

  /// Clears history and cancels any in-flight reply (used on sign-out).
  void clear() {
    _messages.clear();
    _sessionId = null;
    _quizDepth = 0;
    _revision += 1;
    notifyListeners();
  }

  /// Starts a fresh conversation (keeps persisted history on backend).
  void startNewConversation() {
    _messages.clear();
    _sessionId = null;
    _revision += 1;
    notifyListeners();
  }

  /// Returns the recent history to include in a new request.
  List<AiHistoryMessage> historyForRequest({int max = 10}) {
    final start = _messages.length > max ? _messages.length - max : 0;
    return _messages
        .sublist(start)
        .map(
          (message) => AiHistoryMessage(
            role: message.role,
            content: message.text,
          ),
        )
        .toList(growable: false);
  }
}
