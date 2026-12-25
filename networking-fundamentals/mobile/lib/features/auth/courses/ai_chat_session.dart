import 'package:flutter/foundation.dart';

import '../../../core/api/ai_models.dart';

/// One message in the in-memory AI tutor conversation.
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

/// Session-only AI chat state.
///
/// History lives only in memory for the current signed-in session: it is never
/// written to Firestore, SharedPreferences, or SQLite. Sign-out clears it, and
/// starting a quiz hides the conversation, cancels in-flight replies, and
/// blocks new sends until the quiz screen exits.
class AiChatSession extends ChangeNotifier {
  AiChatSession();

  static final AiChatSession instance = AiChatSession();

  final List<AiChatMessage> _messages = [];
  int _revision = 0;
  int _quizDepth = 0;

  List<AiChatMessage> get messages => List.unmodifiable(_messages);

  /// Monotonic token used to discard replies that arrive after a clear or
  /// after a quiz starts.
  int get revision => _revision;

  bool get quizActive => _quizDepth > 0;

  bool isCurrent(int revision) => _revision == revision && !quizActive;

  void addMessage(AiChatMessage message) {
    _messages.add(message);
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
    _quizDepth = 0;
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
