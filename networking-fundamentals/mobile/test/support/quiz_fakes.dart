import 'package:networking_fundamentals/core/api/api_client.dart';
import 'package:networking_fundamentals/core/api/assessment_api.dart';
import 'package:networking_fundamentals/core/api/assessment_models.dart'
    as models;
import 'package:networking_fundamentals/features/auth/courses/quiz_attempt_store.dart';

/// In-memory [QuizAttemptStorage] with controllable write/remove failures.
class MemoryQuizAttemptStorage implements QuizAttemptStorage {
  final Map<String, String> values = <String, String>{};
  bool failWrites = false;
  bool failRemoves = false;
  bool failKeys = false;

  @override
  Future<String?> readString(String key) async => values[key];

  @override
  Future<void> writeString(String key, String value) async {
    if (failWrites) {
      throw StateError('Simulated quiz storage write failure');
    }
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    if (failRemoves) {
      throw StateError('Simulated quiz storage removal failure');
    }
    values.remove(key);
  }

  @override
  Future<Set<String>> keys() async {
    if (failKeys) {
      throw StateError('Simulated quiz storage key listing failure');
    }
    return values.keys.toSet();
  }
}

typedef QuizStartHandler = Future<ApiResult<models.QuizStartResponse>> Function(
  models.QuizStartRequest request,
);

typedef QuizStatusHandler =
    Future<ApiResult<models.QuizStatusResponse>> Function(
      String quizId,
      String? questionIndex,
    );

typedef QuizSaveHandler = Future<ApiResult<models.AnswerSaveResponse>> Function(
  models.AnswerSaveRequest request,
);

typedef QuizFinishHandler =
    Future<ApiResult<models.FinishQuizResponse>> Function(
      models.FinishQuizRequest request,
    );

typedef StudentProgressHandler =
    Future<ApiResult<models.StudentProgressResponse>> Function();

/// Recording fake for the quiz and progress operations used by the UI.
class FakeQuizApi extends AssessmentApi {
  FakeQuizApi({
    this.onStart,
    this.onStatus,
    this.onSave,
    this.onFinish,
    this.onProgress,
  });

  QuizStartHandler? onStart;
  QuizStatusHandler? onStatus;
  QuizSaveHandler? onSave;
  QuizFinishHandler? onFinish;
  StudentProgressHandler? onProgress;

  final List<models.QuizStartRequest> startRequests = [];
  final List<({String quizId, String? questionIndex})> statusRequests = [];
  final List<models.AnswerSaveRequest> saveRequests = [];
  final List<models.FinishQuizRequest> finishRequests = [];
  int progressRequests = 0;

  /// Quiz lifecycle events only, used by the existing entry-point assertions.
  final List<String> events = [];

  @override
  Future<ApiResult<models.QuizStartResponse>> startQuiz({
    required String quizId,
    required String idempotencyKey,
  }) async {
    final request = models.QuizStartRequest(
      quizId: quizId,
      idempotencyKey: idempotencyKey,
    );
    startRequests.add(request);
    events.add('start');
    final handler = onStart;
    if (handler == null) {
      return const ApiFailure(
        'UNEXPECTED_RESPONSE',
        'No start handler configured.',
        200,
      );
    }
    return handler(request);
  }

  @override
  Future<ApiResult<models.QuizStatusResponse>> getQuizStatus({
    required String quizId,
    String? questionIndex,
  }) async {
    statusRequests.add((quizId: quizId, questionIndex: questionIndex));
    events.add('status');
    final handler = onStatus;
    if (handler == null) {
      return const ApiFailure(
        'UNEXPECTED_RESPONSE',
        'No status handler configured.',
        200,
      );
    }
    return handler(quizId, questionIndex);
  }

  @override
  Future<ApiResult<models.AnswerSaveResponse>> saveQuizAnswer({
    required String attemptId,
    required String questionId,
    required String selectedOptionId,
    required int expectedRevision,
    required String idempotencyKey,
  }) async {
    final request = models.AnswerSaveRequest(
      attemptId: attemptId,
      questionId: questionId,
      selectedOptionId: selectedOptionId,
      expectedRevision: expectedRevision,
      idempotencyKey: idempotencyKey,
    );
    saveRequests.add(request);
    events.add('save');
    final handler = onSave;
    if (handler == null) {
      return const ApiFailure(
        'UNEXPECTED_RESPONSE',
        'No save handler configured.',
        200,
      );
    }
    return handler(request);
  }

  @override
  Future<ApiResult<models.FinishQuizResponse>> finishQuiz({
    required String attemptId,
    required String idempotencyKey,
  }) async {
    final request = models.FinishQuizRequest(
      attemptId: attemptId,
      idempotencyKey: idempotencyKey,
    );
    finishRequests.add(request);
    events.add('finish');
    final handler = onFinish;
    if (handler == null) {
      return const ApiFailure(
        'UNEXPECTED_RESPONSE',
        'No finish handler configured.',
        200,
      );
    }
    return handler(request);
  }

  @override
  Future<ApiResult<models.StudentProgressResponse>> getStudentProgress() async {
    progressRequests += 1;
    final handler = onProgress;
    if (handler == null) {
      return const ApiFailure(
        'UNEXPECTED_RESPONSE',
        'No progress handler configured.',
        200,
      );
    }
    return handler();
  }
}
