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
    required this.courseId,
    required this.lessonId,
    required this.sectionId,
    required this.lessonTitle,
    required this.courseTitle,
  });

  factory AiCitation.fromJson(Map<String, dynamic> json) {
    String field(String key) {
      final value = json[key];
      if (value is! String || value.isEmpty) {
        throw FormatException('Missing AI citation field: $key');
      }
      return value;
    }

    return AiCitation(
      sourceId: field('sourceId'),
      courseId: field('courseId'),
      lessonId: field('lessonId'),
      sectionId: field('sectionId'),
      lessonTitle: field('lessonTitle'),
      courseTitle: field('courseTitle'),
    );
  }

  final String sourceId;
  final String courseId;
  final String lessonId;
  final String sectionId;
  final String lessonTitle;
  final String courseTitle;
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
    );
  }

  final String answer;
  final String language;
  final AiChatMode mode;
  final String contentVersion;
  final bool grounded;
  final List<AiCitation> citations;
  final String model;
}
