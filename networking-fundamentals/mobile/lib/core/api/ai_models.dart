/// Models for the N5 trusted AI tutor proxy (`invokeAi`).
///
/// The backend is authoritative for answers, grounding, and citations. These
/// models only parse and validate the documented response shape.
library;

enum AiChatMode { general, course }

enum AiChatRole { user, assistant }

class AiHistoryMessage {
  const AiHistoryMessage({required this.role, required this.content});

  final AiChatRole role;
  final String content;

  String get roleWire => role == AiChatRole.user ? 'user' : 'assistant';

  Map<String, dynamic> toJson() => {'role': roleWire, 'content': content};
}

class AiCitation {
  const AiCitation({
    required this.sourceId,
    this.sourceType,
    this.title,
    this.courseId,
    this.lessonId,
    this.sectionId,
    this.lessonTitle,
    this.courseTitle,
    this.snippet,
    this.score,
  });

  factory AiCitation.fromJson(Map<String, dynamic> json) {
    final sourceId = json['sourceId'];
    if (sourceId is! String || sourceId.isEmpty) {
      throw const FormatException('Missing AI citation field: sourceId');
    }
    String? s(String key) => json[key] is String ? json[key] as String : null;
    double? n(String key) {
      final v = json[key];
      if (v is num) return v.toDouble();
      return null;
    }
    final citation = AiCitation(
      sourceId: sourceId,
      sourceType: s('sourceType'),
      title: s('title'),
      courseId: s('courseId'),
      lessonId: s('lessonId'),
      sectionId: s('sectionId'),
      lessonTitle: s('lessonTitle'),
      courseTitle: s('courseTitle'),
      snippet: s('snippet'),
      score: n('score'),
    );
    // Must have enough identity to display (prevents malformed/empty citations).
    final hasCourseShape = citation.courseTitle != null && citation.lessonTitle != null;
    final hasRefShape = (citation.title != null && citation.title!.isNotEmpty) || citation.sourceType != null;
    if (!hasCourseShape && !hasRefShape) {
      throw const FormatException('Missing AI citation display fields');
    }
    return citation;
  }

  final String sourceId;
  final String? sourceType;
  final String? title;
  final String? courseId;
  final String? lessonId;
  final String? sectionId;
  final String? lessonTitle;
  final String? courseTitle;
  final String? snippet;
  final double? score;

  String displayLabel() {
    final isGeneral = sourceType == 'general_reference' || sourceType == 'local_reference';
    if (isGeneral) {
      final t = (title ?? lessonTitle ?? sourceId).trim();
      return 'General Networking Reference - $t';
    }
    final course = (courseTitle ?? courseId ?? '').trim();
    final lesson = (lessonTitle ?? lessonId ?? '').trim();
    if (course.isNotEmpty && lesson.isNotEmpty) {
      return '$course — $lesson ($sourceId)';
    }
    if (lesson.isNotEmpty) return '$lesson ($sourceId)';
    return (title ?? sourceId).trim();
  }
}

class AiChatReply {
  const AiChatReply({
    required this.answer,
    required this.language,
    required this.mode,
    required this.contentVersion,
    required this.grounded,
    required this.citations,
    required this.model,
    this.sessionId,
    this.messageId,
    this.warning,
  });

  factory AiChatReply.fromJson(Map<String, dynamic> json) {
    final answer = json['answer'];
    final language = json['language'];
    final mode = json['mode'];
    final contentVersion = json['contentVersion'];
    final grounded = json['grounded'];
    final model = json['model'];
    final rawCitations = json['citations'];

    if (answer is! String ||
        (language != 'en' && language != 'ar') ||
        (mode != 'general' && mode != 'course') ||
        contentVersion is! String ||
        contentVersion.isEmpty ||
        grounded is! bool ||
        model is! String ||
        rawCitations is! List) {
      throw const FormatException('Invalid AI chat response.');
    }

    return AiChatReply(
      answer: answer,
      language: language as String,
      mode: mode == 'course' ? AiChatMode.course : AiChatMode.general,
      contentVersion: contentVersion,
      grounded: grounded,
      citations: rawCitations.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid AI citation.');
        }
        return AiCitation.fromJson(item);
      }).toList(growable: false),
      model: model,
      sessionId: json['sessionId'] is String ? json['sessionId'] as String : null,
      messageId: json['messageId'] is String ? json['messageId'] as String : null,
      warning: json['warning'] is String ? json['warning'] as String : null,
    );
  }

  final String answer;
  final String language;
  final AiChatMode mode;
  final String contentVersion;
  final bool grounded;
  final List<AiCitation> citations;
  final String model;
  final String? sessionId;
  final String? messageId;
  final String? warning;
}

class AiSessionSummary {
  const AiSessionSummary({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.messageCount = 0,
    this.lastMessageAt,
  });

  factory AiSessionSummary.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final updatedAt = json['updated_at'] ?? json['updatedAt'];
    if (id is! String || title is! String || updatedAt is! String) {
      throw const FormatException('Invalid AI session.');
    }
    return AiSessionSummary(
      id: id,
      title: title,
      updatedAt: updatedAt,
      lastMessageAt: (json['last_message_at'] ?? json['lastMessageAt']) is String
          ? (json['last_message_at'] ?? json['lastMessageAt']) as String
          : null,
      messageCount: json['message_count'] is int ? json['message_count'] as int : (json['messageCount'] is int ? json['messageCount'] as int : 0),
    );
  }

  final String id;
  final String title;
  final String updatedAt;
  final String? lastMessageAt;
  final int messageCount;
}

class AiStoredMessage {
  const AiStoredMessage({required this.id, required this.role, required this.content, required this.createdAt, this.grounded, this.model, this.sources = const []});

  factory AiStoredMessage.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final role = json['role'];
    final content = json['content'];
    final createdAt = json['created_at'] ?? json['createdAt'];
    if (id is! String || role is! String || content is! String || createdAt is! String) {
      throw const FormatException('Invalid AI message.');
    }
    final rawSources = json['sources'];
    return AiStoredMessage(
      id: id,
      role: role == 'assistant' ? AiChatRole.assistant : AiChatRole.user,
      content: content,
      createdAt: createdAt,
      grounded: json['grounded'] is bool ? json['grounded'] as bool : null,
      model: json['model'] is String ? json['model'] as String : null,
      sources: rawSources is List
          ? rawSources.whereType<Map<String, dynamic>>().map(AiCitation.fromJson).toList(growable: false)
          : const [],
    );
  }

  final String id;
  final AiChatRole role;
  final String content;
  final String createdAt;
  final bool? grounded;
  final String? model;
  final List<AiCitation> sources;
}
