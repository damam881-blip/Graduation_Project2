// Typed models for the six N4 assessment/progress operations
// (backend/docs/api-contract.md section 9).
//
// Response models parse the `data` object of the backend
// `{success: true, data: ...}` envelope. Required fields and documented
// nullable fields must be present; missing or malformed fields throw
// [FormatException] with no invented defaults. Timestamps arrive as ISO-8601
// strings and are parsed into [DateTime].

/// Localized text: `{en, ar}`.
class LocalizedText {
  const LocalizedText({required this.en, required this.ar});

  final String en;
  final String ar;

  factory LocalizedText.fromJson(Map<String, dynamic> json) {
    return LocalizedText(
      en: _string(_field(json, 'en'), 'LocalizedText.en'),
      ar: _string(_field(json, 'ar'), 'LocalizedText.ar'),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'en': en, 'ar': ar};
}

dynamic _field(Map<String, dynamic> json, String name) {
  if (!json.containsKey(name)) {
    throw FormatException('Missing required field $name.');
  }
  return json[name];
}

String _string(dynamic value, String field) {
  if (value is! String) {
    throw FormatException('Field $field must be a string.');
  }
  return value;
}

int _int(dynamic value, String field) {
  if (value is! int) {
    throw FormatException('Field $field must be an integer.');
  }
  return value;
}

bool _bool(dynamic value, String field) {
  if (value is! bool) {
    throw FormatException('Field $field must be a boolean.');
  }
  return value;
}

DateTime _dateTime(dynamic value, String field) {
  if (value is! String) {
    throw FormatException('Field $field must be an ISO-8601 string.');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw FormatException('Field $field is not a valid ISO-8601 timestamp.');
  }
  return parsed;
}

Map<String, dynamic> _map(dynamic value, String field) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('Field $field must be a map.');
  }
  return value;
}

String? _nullableString(dynamic value, String field) {
  return value == null ? null : _string(value, field);
}

int? _nullableInt(dynamic value, String field) {
  return value == null ? null : _int(value, field);
}

DateTime? _nullableDateTime(dynamic value, String field) {
  return value == null ? null : _dateTime(value, field);
}

LocalizedText? _nullableLocalized(dynamic value, String field) {
  return value == null ? null : LocalizedText.fromJson(_map(value, field));
}

/// A multiple-choice option: `{optionId, text: {en, ar}}`.
class QuizOption {
  const QuizOption({required this.optionId, required this.text});

  final String optionId;
  final LocalizedText text;

  factory QuizOption.fromJson(Map<String, dynamic> json) {
    return QuizOption(
      optionId: _string(_field(json, 'optionId'), 'optionId'),
      text: LocalizedText.fromJson(_map(_field(json, 'text'), 'text')),
    );
  }
}

/// A quiz question as delivered by `startQuiz` / `getQuizStatus`.
class QuizQuestion {
  const QuizQuestion({
    required this.questionIndex,
    required this.questionId,
    required this.type,
    required this.prompt,
    required this.options,
  });

  final int questionIndex;
  final String questionId;

  /// Question type; the backend currently delivers `mcq`.
  final String type;
  final LocalizedText prompt;
  final List<QuizOption> options;

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    final optionsJson = _field(json, 'options');
    if (optionsJson is! List) {
      throw FormatException('Field options must be a list.');
    }
    return QuizQuestion(
      questionIndex: _int(_field(json, 'questionIndex'), 'questionIndex'),
      questionId: _string(_field(json, 'questionId'), 'questionId'),
      type: _string(_field(json, 'type'), 'type'),
      prompt: LocalizedText.fromJson(_map(_field(json, 'prompt'), 'prompt')),
      options: optionsJson
          .map((option) => QuizOption.fromJson(_map(option, 'option')))
          .toList(growable: false),
    );
  }
}

/// An acknowledged answer: `{selectedOptionId, answerRevision, savedAt}`.
class AcknowledgedAnswer {
  const AcknowledgedAnswer({
    required this.selectedOptionId,
    required this.answerRevision,
    required this.savedAt,
  });

  final String selectedOptionId;
  final int answerRevision;
  final DateTime savedAt;

  factory AcknowledgedAnswer.fromJson(Map<String, dynamic> json) {
    return AcknowledgedAnswer(
      selectedOptionId: _string(
        _field(json, 'selectedOptionId'),
        'selectedOptionId',
      ),
      answerRevision: _int(_field(json, 'answerRevision'), 'answerRevision'),
      savedAt: _dateTime(_field(json, 'savedAt'), 'savedAt'),
    );
  }
}

/// `POST /submitCheckpointAnswer` request:
/// `{checkpointId, lessonId, selectedOptionId, idempotencyKey}`.
class CheckpointAnswerRequest {
  const CheckpointAnswerRequest({
    required this.checkpointId,
    required this.lessonId,
    required this.selectedOptionId,
    required this.idempotencyKey,
  });

  final String checkpointId;
  final String lessonId;
  final String selectedOptionId;
  final String idempotencyKey;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'checkpointId': checkpointId,
    'lessonId': lessonId,
    'selectedOptionId': selectedOptionId,
    'idempotencyKey': idempotencyKey,
  };
}

/// `POST /submitCheckpointAnswer` response data.
class CheckpointAnswerResponse {
  const CheckpointAnswerResponse({
    required this.correct,
    required this.checkpointPassed,
    required this.contentVersion,
    required this.explanation,
  });

  final bool correct;
  final bool checkpointPassed;
  final String contentVersion;

  /// Nullable: non-null only when [correct] is true.
  final LocalizedText? explanation;

  factory CheckpointAnswerResponse.fromJson(Map<String, dynamic> json) {
    return CheckpointAnswerResponse(
      correct: _bool(_field(json, 'correct'), 'correct'),
      checkpointPassed: _bool(
        _field(json, 'checkpointPassed'),
        'checkpointPassed',
      ),
      contentVersion: _string(_field(json, 'contentVersion'), 'contentVersion'),
      explanation: _nullableLocalized(
        _field(json, 'explanation'),
        'explanation',
      ),
    );
  }
}

/// `POST /startQuiz` request: `{quizId, idempotencyKey}`.
class QuizStartRequest {
  const QuizStartRequest({required this.quizId, required this.idempotencyKey});

  final String quizId;
  final String idempotencyKey;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'quizId': quizId,
    'idempotencyKey': idempotencyKey,
  };
}

/// `POST /startQuiz` response data.
class QuizStartResponse {
  const QuizStartResponse({
    required this.attemptId,
    required this.quizId,
    required this.questionCount,
    required this.startedAt,
    required this.deadlineAt,
    required this.status,
    required this.question,
  });

  final String attemptId;
  final String quizId;
  final int questionCount;
  final DateTime startedAt;

  /// Server-authoritative attempt deadline; never extended by the client.
  final DateTime deadlineAt;

  /// Attempt status; `startQuiz` returns `active`.
  final String status;
  final QuizQuestion question;

  factory QuizStartResponse.fromJson(Map<String, dynamic> json) {
    return QuizStartResponse(
      attemptId: _string(_field(json, 'attemptId'), 'attemptId'),
      quizId: _string(_field(json, 'quizId'), 'quizId'),
      questionCount: _int(_field(json, 'questionCount'), 'questionCount'),
      startedAt: _dateTime(_field(json, 'startedAt'), 'startedAt'),
      deadlineAt: _dateTime(_field(json, 'deadlineAt'), 'deadlineAt'),
      status: _string(_field(json, 'status'), 'status'),
      question: QuizQuestion.fromJson(
        _map(_field(json, 'question'), 'question'),
      ),
    );
  }
}

/// `GET /getQuizStatus` response data.
class QuizStatusResponse {
  const QuizStatusResponse({
    required this.attemptId,
    required this.quizId,
    required this.status,
    required this.deadlineAt,
    required this.question,
    required this.acknowledgedAnswer,
  });

  final String attemptId;
  final String quizId;

  /// Attempt status; `getQuizStatus` describes the active attempt.
  final String status;

  /// Server-authoritative attempt deadline.
  final DateTime deadlineAt;
  final QuizQuestion question;

  /// Nullable: null means no answer has been acknowledged for the question.
  final AcknowledgedAnswer? acknowledgedAnswer;

  factory QuizStatusResponse.fromJson(Map<String, dynamic> json) {
    return QuizStatusResponse(
      attemptId: _string(_field(json, 'attemptId'), 'attemptId'),
      quizId: _string(_field(json, 'quizId'), 'quizId'),
      status: _string(_field(json, 'status'), 'status'),
      deadlineAt: _dateTime(_field(json, 'deadlineAt'), 'deadlineAt'),
      question: QuizQuestion.fromJson(
        _map(_field(json, 'question'), 'question'),
      ),
      acknowledgedAnswer: _nullableAnswer(_field(json, 'acknowledgedAnswer')),
    );
  }
}

AcknowledgedAnswer? _nullableAnswer(dynamic value) {
  return value == null
      ? null
      : AcknowledgedAnswer.fromJson(_map(value, 'acknowledgedAnswer'));
}

/// `POST /saveQuizAnswer` request:
/// `{attemptId, questionId, selectedOptionId, expectedRevision, idempotencyKey}`.
class AnswerSaveRequest {
  const AnswerSaveRequest({
    required this.attemptId,
    required this.questionId,
    required this.selectedOptionId,
    required this.expectedRevision,
    required this.idempotencyKey,
  });

  final String attemptId;
  final String questionId;
  final String selectedOptionId;
  final int expectedRevision;
  final String idempotencyKey;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'attemptId': attemptId,
    'questionId': questionId,
    'selectedOptionId': selectedOptionId,
    'expectedRevision': expectedRevision,
    'idempotencyKey': idempotencyKey,
  };
}

/// `POST /saveQuizAnswer` response data.
class AnswerSaveResponse {
  const AnswerSaveResponse({
    required this.attemptId,
    required this.questionId,
    required this.selectedOptionId,
    required this.answerRevision,
    required this.savedAt,
  });

  final String attemptId;
  final String questionId;
  final String selectedOptionId;
  final int answerRevision;
  final DateTime savedAt;

  factory AnswerSaveResponse.fromJson(Map<String, dynamic> json) {
    return AnswerSaveResponse(
      attemptId: _string(_field(json, 'attemptId'), 'attemptId'),
      questionId: _string(_field(json, 'questionId'), 'questionId'),
      selectedOptionId: _string(
        _field(json, 'selectedOptionId'),
        'selectedOptionId',
      ),
      answerRevision: _int(_field(json, 'answerRevision'), 'answerRevision'),
      savedAt: _dateTime(_field(json, 'savedAt'), 'savedAt'),
    );
  }
}

/// `POST /finishQuiz` request: `{attemptId, idempotencyKey}`.
class FinishQuizRequest {
  const FinishQuizRequest({
    required this.attemptId,
    required this.idempotencyKey,
  });

  final String attemptId;
  final String idempotencyKey;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'attemptId': attemptId,
    'idempotencyKey': idempotencyKey,
  };
}

/// A review item for one question of the final result.
class ReviewItem {
  const ReviewItem({
    required this.questionId,
    required this.selectedOptionId,
    required this.correctOptionId,
    required this.isCorrect,
    required this.explanation,
  });

  final String questionId;

  /// Nullable when the question was left unanswered (graded incorrect).
  final String? selectedOptionId;
  final String correctOptionId;
  final bool isCorrect;
  final LocalizedText explanation;

  factory ReviewItem.fromJson(Map<String, dynamic> json) {
    return ReviewItem(
      questionId: _string(_field(json, 'questionId'), 'questionId'),
      selectedOptionId: _nullableString(
        _field(json, 'selectedOptionId'),
        'selectedOptionId',
      ),
      correctOptionId: _string(
        _field(json, 'correctOptionId'),
        'correctOptionId',
      ),
      isCorrect: _bool(_field(json, 'isCorrect'), 'isCorrect'),
      explanation: LocalizedText.fromJson(
        _map(_field(json, 'explanation'), 'explanation'),
      ),
    );
  }
}

/// `POST /finishQuiz` response data.
class FinishQuizResponse {
  const FinishQuizResponse({
    required this.attemptId,
    required this.quizId,
    required this.status,
    required this.correctCount,
    required this.questionCount,
    required this.scorePercent,
    required this.passed,
    required this.finalizedAt,
    required this.review,
  });

  final String attemptId;
  final String quizId;

  /// Terminal attempt status: `finalized` or `expired`.
  final String status;
  final int correctCount;
  final int questionCount;
  final int scorePercent;
  final bool passed;
  final DateTime finalizedAt;
  final List<ReviewItem> review;

  factory FinishQuizResponse.fromJson(Map<String, dynamic> json) {
    final reviewJson = _field(json, 'review');
    if (reviewJson is! List) {
      throw FormatException('Field review must be a list.');
    }
    return FinishQuizResponse(
      attemptId: _string(_field(json, 'attemptId'), 'attemptId'),
      quizId: _string(_field(json, 'quizId'), 'quizId'),
      status: _string(_field(json, 'status'), 'status'),
      correctCount: _int(_field(json, 'correctCount'), 'correctCount'),
      questionCount: _int(_field(json, 'questionCount'), 'questionCount'),
      scorePercent: _int(_field(json, 'scorePercent'), 'scorePercent'),
      passed: _bool(_field(json, 'passed'), 'passed'),
      finalizedAt: _dateTime(_field(json, 'finalizedAt'), 'finalizedAt'),
      review: reviewJson
          .map((item) => ReviewItem.fromJson(_map(item, 'review item')))
          .toList(growable: false),
    );
  }
}

/// Course progress projection (from `getStudentProgress`).
class CourseProgressView {
  const CourseProgressView({
    required this.courseId,
    required this.order,
    required this.status,
    required this.unlockedAt,
    required this.unlockSource,
    required this.completedAt,
    required this.finalPassedAt,
    required this.finalBestScore,
    required this.finalBestTotal,
    required this.contentVersion,
    required this.updatedAt,
  });

  final String courseId;
  final int order;

  /// `locked`, `unlocked`, `inProgress`, or `completed`.
  final String status;
  final DateTime? unlockedAt;

  /// Nullable: `default`, `finalPass`, `admin`, or null.
  final String? unlockSource;
  final DateTime? completedAt;
  final DateTime? finalPassedAt;
  final int? finalBestScore;
  final int finalBestTotal;
  final String contentVersion;
  final DateTime updatedAt;

  factory CourseProgressView.fromJson(Map<String, dynamic> json) {
    return CourseProgressView(
      courseId: _string(_field(json, 'courseId'), 'courseId'),
      order: _int(_field(json, 'order'), 'order'),
      status: _string(_field(json, 'status'), 'status'),
      unlockedAt: _nullableDateTime(_field(json, 'unlockedAt'), 'unlockedAt'),
      unlockSource: _nullableString(
        _field(json, 'unlockSource'),
        'unlockSource',
      ),
      completedAt: _nullableDateTime(
        _field(json, 'completedAt'),
        'completedAt',
      ),
      finalPassedAt: _nullableDateTime(
        _field(json, 'finalPassedAt'),
        'finalPassedAt',
      ),
      finalBestScore: _nullableInt(
        _field(json, 'finalBestScore'),
        'finalBestScore',
      ),
      finalBestTotal: _int(_field(json, 'finalBestTotal'), 'finalBestTotal'),
      contentVersion: _string(_field(json, 'contentVersion'), 'contentVersion'),
      updatedAt: _dateTime(_field(json, 'updatedAt'), 'updatedAt'),
    );
  }
}

/// Lesson progress projection.
class LessonProgressView {
  const LessonProgressView({
    required this.lessonId,
    required this.courseId,
    required this.lessonOrder,
    required this.checkpointPassed,
    required this.checkpointPassedAt,
    required this.checkpointContentVersion,
    required this.isCompleted,
    required this.completedAt,
    required this.lessonQuizPassed,
    required this.lessonQuizBestScore,
    required this.lastAttemptId,
    required this.contentVersion,
    required this.updatedAt,
  });

  final String lessonId;
  final String courseId;
  final int lessonOrder;
  final bool checkpointPassed;
  final DateTime? checkpointPassedAt;

  /// Nullable until the checkpoint has passed.
  final String? checkpointContentVersion;
  final bool isCompleted;
  final DateTime? completedAt;
  final bool lessonQuizPassed;
  final int? lessonQuizBestScore;
  final String? lastAttemptId;
  final String contentVersion;
  final DateTime updatedAt;

  factory LessonProgressView.fromJson(Map<String, dynamic> json) {
    return LessonProgressView(
      lessonId: _string(_field(json, 'lessonId'), 'lessonId'),
      courseId: _string(_field(json, 'courseId'), 'courseId'),
      lessonOrder: _int(_field(json, 'lessonOrder'), 'lessonOrder'),
      checkpointPassed: _bool(
        _field(json, 'checkpointPassed'),
        'checkpointPassed',
      ),
      checkpointPassedAt: _nullableDateTime(
        _field(json, 'checkpointPassedAt'),
        'checkpointPassedAt',
      ),
      checkpointContentVersion: _nullableString(
        _field(json, 'checkpointContentVersion'),
        'checkpointContentVersion',
      ),
      isCompleted: _bool(_field(json, 'isCompleted'), 'isCompleted'),
      completedAt: _nullableDateTime(
        _field(json, 'completedAt'),
        'completedAt',
      ),
      lessonQuizPassed: _bool(
        _field(json, 'lessonQuizPassed'),
        'lessonQuizPassed',
      ),
      lessonQuizBestScore: _nullableInt(
        _field(json, 'lessonQuizBestScore'),
        'lessonQuizBestScore',
      ),
      lastAttemptId: _nullableString(
        _field(json, 'lastAttemptId'),
        'lastAttemptId',
      ),
      contentVersion: _string(_field(json, 'contentVersion'), 'contentVersion'),
      updatedAt: _dateTime(_field(json, 'updatedAt'), 'updatedAt'),
    );
  }
}

/// Quiz progress projection.
class QuizProgressView {
  const QuizProgressView({
    required this.quizId,
    required this.cycleNumber,
    required this.cycleAttemptsUsed,
    required this.cooldownUntil,
    required this.bestCorrectCount,
    required this.bestScorePercent,
    required this.totalAttempts,
    required this.passedAt,
    required this.updatedAt,
  });

  final String quizId;
  final int cycleNumber;
  final int cycleAttemptsUsed;
  final DateTime? cooldownUntil;
  final int? bestCorrectCount;
  final int? bestScorePercent;
  final int totalAttempts;
  final DateTime? passedAt;
  final DateTime updatedAt;

  factory QuizProgressView.fromJson(Map<String, dynamic> json) {
    return QuizProgressView(
      quizId: _string(_field(json, 'quizId'), 'quizId'),
      cycleNumber: _int(_field(json, 'cycleNumber'), 'cycleNumber'),
      cycleAttemptsUsed: _int(
        _field(json, 'cycleAttemptsUsed'),
        'cycleAttemptsUsed',
      ),
      cooldownUntil: _nullableDateTime(
        _field(json, 'cooldownUntil'),
        'cooldownUntil',
      ),
      bestCorrectCount: _nullableInt(
        _field(json, 'bestCorrectCount'),
        'bestCorrectCount',
      ),
      bestScorePercent: _nullableInt(
        _field(json, 'bestScorePercent'),
        'bestScorePercent',
      ),
      totalAttempts: _int(_field(json, 'totalAttempts'), 'totalAttempts'),
      passedAt: _nullableDateTime(_field(json, 'passedAt'), 'passedAt'),
      updatedAt: _dateTime(_field(json, 'updatedAt'), 'updatedAt'),
    );
  }
}

/// `GET /getStudentProgress` response data: `{courses, lessons, quizzes}`.
class StudentProgressResponse {
  const StudentProgressResponse({
    required this.courses,
    required this.lessons,
    required this.quizzes,
  });

  final List<CourseProgressView> courses;
  final List<LessonProgressView> lessons;
  final List<QuizProgressView> quizzes;

  factory StudentProgressResponse.fromJson(Map<String, dynamic> json) {
    final coursesJson = _field(json, 'courses');
    final lessonsJson = _field(json, 'lessons');
    final quizzesJson = _field(json, 'quizzes');
    if (coursesJson is! List || lessonsJson is! List || quizzesJson is! List) {
      throw FormatException(
        'Fields courses, lessons, and quizzes must be lists.',
      );
    }
    return StudentProgressResponse(
      courses: coursesJson
          .map((item) => CourseProgressView.fromJson(_map(item, 'course')))
          .toList(growable: false),
      lessons: lessonsJson
          .map((item) => LessonProgressView.fromJson(_map(item, 'lesson')))
          .toList(growable: false),
      quizzes: quizzesJson
          .map((item) => QuizProgressView.fromJson(_map(item, 'quiz')))
          .toList(growable: false),
    );
  }
}
