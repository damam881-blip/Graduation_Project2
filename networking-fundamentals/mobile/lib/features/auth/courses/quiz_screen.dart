import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/assessment_api.dart';
import '../../../core/api/assessment_models.dart' as assessment;
import 'ai_chat_session.dart';
import 'checkpoint_idempotency.dart';
import 'quiz_attempt_store.dart';
import 'quiz_result_screen.dart';
import 'quiz_timer.dart';

/// Resolves the signed-in user's UID. Guests return null and are handled by the
/// backend's authentication gate.
String? defaultQuizCurrentUid() {
  try {
    return FirebaseAuth.instance.currentUser?.uid;
  } catch (_) {
    return null;
  }
}

enum _SaveNotice { revisionConflict }

class _PendingSave {
  const _PendingSave({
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

  bool matches({
    required String attemptId,
    required String questionId,
    required String selectedOptionId,
    required int expectedRevision,
  }) {
    return this.attemptId == attemptId &&
        this.questionId == questionId &&
        this.selectedOptionId == selectedOptionId &&
        this.expectedRevision == expectedRevision;
  }
}

/// Lesson/final quiz attempt UI.
///
/// Quiz content and grading are server-owned. This screen only starts/resumes
/// attempts, saves explicitly selected answers with revision + idempotency
/// protection, and requests server verification at the deadline. It never
/// computes correctness, grades, or pass/fail locally.
class QuizScreen extends StatefulWidget {
  const QuizScreen({
    super.key,
    required this.quizId,
    required this.quizType,
    this.quizTitle,
    this.assessmentApi,
    this.attemptStore,
    this.currentUid,
    this.monotonicClock,
    this.wallClock,
    this.httpClientFactory,
    this.onFinished,
  });

  final String quizId;
  final QuizType quizType;
  final String? quizTitle;

  /// Injectable for tests; production builds a decorated HTTP client that
  /// captures the server `Date` response header.
  final AssessmentApi? assessmentApi;
  final QuizAttemptStore? attemptStore;
  final String? Function()? currentUid;
  final MonotonicClock? monotonicClock;
  final WallClock? wallClock;

  /// Creates the internal default HTTP client when [assessmentApi] is omitted.
  /// The screen owns and closes only a client created here; an injected
  /// [assessmentApi] and its shared HTTP client are never closed by the screen.
  final http.Client Function()? httpClientFactory;

  /// Receives the complete server terminal response once, alongside the
  /// automatic transition to [QuizResultScreen].
  final ValueChanged<assessment.FinishQuizResponse>? onFinished;

  @override
  State<QuizScreen> createState() => QuizScreenState();
}

class QuizScreenState extends State<QuizScreen> with WidgetsBindingObserver {
  late final AssessmentApi _assessmentApi;
  late final QuizAttemptStore _attemptStore;
  late final WallClock _wallClock;
  http.Client? _ownedHttpClient;
  int _statusRequestGeneration = 0;

  String? _uid;
  bool _initializing = false;
  bool _loading = true;
  ApiFailure? _startupFailure;

  String? _attemptId;
  int _questionCount = 0;
  int _questionIndex = 0;
  int _lastViewedIndex = 0;
  assessment.QuizQuestion? _question;
  assessment.AcknowledgedAnswer? _acknowledged;
  String? _selectedOptionId;

  bool _loadingQuestion = false;
  int? _loadingQuestionIndex;
  ApiFailure? _questionFailure;

  bool _saving = false;
  _PendingSave? _pendingSave;
  ApiFailure? _saveFailure;
  bool _saveFailureNeedsRefresh = false;
  _SaveNotice? _saveNotice;

  bool _finishing = false;
  String? _finishIdempotencyKey;
  ApiFailure? _finishFailure;
  assessment.FinishQuizResponse? _terminalResponse;
  bool _terminalNotified = false;

  QuizTimer? _timer;
  Timer? _ticker;
  String _displayTime = '00:00';
  bool _expiryTriggerArmed = true;

  bool _syncInFlight = false;
  bool _syncForExpiry = false;
  ApiFailure? _syncFailure;

  bool _allowPop = false;

  /// Complete server-confirmed terminal response, retained for Part 4.
  assessment.FinishQuizResponse? get terminalResponse => _terminalResponse;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // N5-06: while a quiz screen is open the AI tutor is hidden/blocked and
    // any in-flight reply is discarded. dispose() releases this hold.
    AiChatSession.instance.enterQuiz();
    _wallClock = widget.wallClock ?? () => DateTime.now().toUtc();
    final injectedApi = widget.assessmentApi;
    if (injectedApi != null) {
      _assessmentApi = injectedApi;
    } else {
      final ownedClient = ServerDateCapturingClient(
        widget.httpClientFactory?.call() ?? http.Client(),
      );
      _ownedHttpClient = ownedClient;
      _assessmentApi = AssessmentApi(
        client: ApiClient(httpClient: ownedClient),
      );
    }
    _attemptStore = widget.attemptStore ?? QuizAttemptStore();
    unawaited(_initialize());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AiChatSession.instance.exitQuiz();
    _stopTicker();
    final ownedClient = _ownedHttpClient;
    _ownedHttpClient = null;
    ownedClient?.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    if (_terminalResponse != null ||
        _loading ||
        _startupFailure != null ||
        _attemptId == null ||
        _finishing ||
        _saving ||
        _loadingQuestion ||
        _hasNonRetryableFailure()) {
      return;
    }
    unawaited(_syncFromServer(fromExpiry: false));
  }

  int _beginStatusRequest() => ++_statusRequestGeneration;

  void _invalidateStatusRequests() {
    _statusRequestGeneration += 1;
  }

  bool _isCurrentStatusRequest(int generation) {
    return mounted &&
        generation == _statusRequestGeneration &&
        _terminalResponse == null;
  }

  bool _hasNonRetryableFailure() {
    for (final failure in <ApiFailure?>[
      _questionFailure,
      _saveFailure,
      _finishFailure,
      _syncFailure,
    ]) {
      if (failure != null && !_showRetryFor(failure)) {
        return true;
      }
    }
    return false;
  }

  Future<Dated<ApiResult<T>>> _call<T>(
    Future<ApiResult<T>> Function() action,
  ) async {
    try {
      return await runWithServerDate(action);
    } catch (_) {
      return Dated<ApiResult<T>>(
        value: const ApiFailure(
          'UNEXPECTED_RESPONSE',
          'Unexpected response from the backend.',
          200,
        ),
        serverDate: null,
      );
    }
  }

  Future<void> _initialize() async {
    if (_initializing) {
      return;
    }
    _initializing = true;
    if (mounted) {
      setState(() {
        _loading = true;
        _startupFailure = null;
      });
    }

    try {
      if (widget.quizId.trim().isEmpty) {
        if (mounted) {
          setState(() {
            _loading = false;
            _startupFailure = const ApiFailure(
              'MISSING_QUIZ_ID',
              'Missing quiz identifier.',
              400,
            );
          });
        }
        return;
      }

      _uid = (widget.currentUid ?? defaultQuizCurrentUid)();

      QuizAttemptRecord? record;
      final uid = _uid;
      if (uid != null && uid.trim().isNotEmpty) {
        record = await _attemptStore.read(uid: uid, quizId: widget.quizId);
      }
      if (!mounted) {
        return;
      }

      if (record != null) {
        await _recoverFromRecord(record);
      } else {
        await _startFreshQuiz();
      }
    } finally {
      _initializing = false;
    }
  }

  Future<void> _recoverFromRecord(QuizAttemptRecord record) async {
    final generation = _beginStatusRequest();
    final dated = await _call(
      () => _assessmentApi.getQuizStatus(
        quizId: widget.quizId,
        questionIndex: '${record.lastViewedIndex}',
      ),
    );
    if (!_isCurrentStatusRequest(generation)) {
      return;
    }

    final result = dated.value;
    if (result is ApiSuccess<assessment.QuizStatusResponse>) {
      final status = result.data;
      if (status.quizId != widget.quizId ||
          status.attemptId != record.attemptId) {
        await _clearAndStartFresh();
        return;
      }

      if (status.status == 'active') {
        if (!_isQuestionValid(
          status.question,
          questionCount: record.questionCount,
          expectedIndex: record.lastViewedIndex,
        )) {
          await _clearAndStartFresh();
          return;
        }
        _attemptId = record.attemptId;
        _questionCount = record.questionCount;
        setState(() {
          _applyQuestionAndTimer(
            status.question,
            status.acknowledgedAnswer,
            status.deadlineAt,
            dated.serverDate,
            preserveUnsavedSelection: false,
          );
          _loading = false;
          _startupFailure = null;
        });
        _expiryTriggerArmed = true;
        _ensureTicker();
        unawaited(_persistRecovery());
        return;
      }

      if (status.status == 'expired' || status.status == 'finalized') {
        _attemptId = record.attemptId;
        _questionCount = record.questionCount;
        await _completeRecoveredAttempt(record.attemptId);
        return;
      }

      await _clearAndStartFresh();
      return;
    }

    if (result is ApiFailure) {
      if (result.code == 'NOT_FOUND' || result.code == 'INVALID_REQUEST') {
        await _clearAndStartFresh();
        return;
      }
      if (result.code == 'STATE_CONFLICT') {
        _attemptId = record.attemptId;
        _questionCount = record.questionCount;
        await _completeRecoveredAttempt(record.attemptId);
        return;
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _startupFailure = result;
        });
      }
    }
  }

  Future<void> _completeRecoveredAttempt(String attemptId) async {
    _invalidateStatusRequests();
    final key = _finishIdempotencyKey ??= generateIdempotencyKey();
    final dated = await _call(
      () =>
          _assessmentApi.finishQuiz(attemptId: attemptId, idempotencyKey: key),
    );
    if (!mounted) {
      return;
    }

    final result = dated.value;
    if (result is ApiSuccess<assessment.FinishQuizResponse>) {
      if (!_isValidTerminal(result.data, attemptId: attemptId)) {
        setState(() {
          _loading = false;
          _startupFailure = const ApiFailure(
            'UNEXPECTED_RESPONSE',
            'Unexpected response from the backend.',
            200,
          );
        });
        return;
      }
      await _handleTerminalSuccess(result.data);
      return;
    }

    if (result is ApiFailure) {
      if (result.code == 'NOT_FOUND') {
        await _clearAndStartFresh();
        return;
      }
      setState(() {
        _loading = false;
        _startupFailure = result;
      });
    }
  }

  Future<void> _startFreshQuiz() async {
    _invalidateStatusRequests();
    _finishIdempotencyKey = null;
    _finishFailure = null;
    _terminalNotified = false;

    final dated = await _call(
      () => _assessmentApi.startQuiz(
        quizId: widget.quizId,
        idempotencyKey: generateIdempotencyKey(),
      ),
    );
    if (!mounted) {
      return;
    }

    final result = dated.value;
    if (result is ApiSuccess<assessment.QuizStartResponse>) {
      final data = result.data;
      if (data.quizId != widget.quizId ||
          data.attemptId.trim().isEmpty ||
          data.questionCount <= 0 ||
          data.status != 'active' ||
          !_isQuestionValid(
            data.question,
            questionCount: data.questionCount,
            expectedIndex: 0,
          )) {
        setState(() {
          _loading = false;
          _startupFailure = const ApiFailure(
            'UNEXPECTED_RESPONSE',
            'Unexpected response from the backend.',
            200,
          );
        });
        return;
      }

      _attemptId = data.attemptId;
      _questionCount = data.questionCount;
      _questionIndex = 0;
      _lastViewedIndex = 0;
      _selectedOptionId = null;
      _acknowledged = null;
      _pendingSave = null;
      _saveFailure = null;
      _saveFailureNeedsRefresh = false;
      _saveNotice = null;
      _questionFailure = null;
      _loadingQuestion = false;
      _finishFailure = null;
      _terminalResponse = null;
      _timer = null;

      setState(() {
        _applyQuestionAndTimer(
          data.question,
          null,
          data.deadlineAt,
          dated.serverDate,
          preserveUnsavedSelection: false,
        );
        _loading = false;
        _startupFailure = null;
      });
      _expiryTriggerArmed = true;
      _ensureTicker();
      await _persistRecovery();
      return;
    }

    if (result is ApiFailure) {
      setState(() {
        _loading = false;
        _startupFailure = result;
      });
    }
  }

  Future<void> _clearAndStartFresh() async {
    _invalidateStatusRequests();
    await _clearRecovery();
    if (!mounted) {
      return;
    }
    _stopTicker();
    setState(() {
      _timer = null;
      _attemptId = null;
      _question = null;
      _acknowledged = null;
      _selectedOptionId = null;
      _pendingSave = null;
      _saveFailure = null;
      _saveFailureNeedsRefresh = false;
      _saveNotice = null;
      _questionFailure = null;
      _loadingQuestion = false;
      _loadingQuestionIndex = null;
      _syncInFlight = false;
      _syncFailure = null;
      _finishing = false;
      _finishFailure = null;
      _finishIdempotencyKey = null;
      _terminalResponse = null;
      _terminalNotified = false;
      _questionIndex = 0;
      _lastViewedIndex = 0;
      _questionCount = 0;
      _displayTime = '00:00';
      _startupFailure = null;
      _loading = true;
    });
    await _startFreshQuiz();
  }

  Future<void> _clearRecovery() async {
    final uid = _uid;
    if (uid == null || uid.trim().isEmpty) {
      return;
    }
    await _attemptStore.clear(uid: uid, quizId: widget.quizId);
  }

  Future<void> _persistRecovery() async {
    final uid = _uid;
    final attemptId = _attemptId;
    final questionCount = _questionCount;
    if (uid == null ||
        uid.trim().isEmpty ||
        attemptId == null ||
        attemptId.trim().isEmpty ||
        questionCount <= 0) {
      return;
    }
    var index = _lastViewedIndex;
    if (index < 0) {
      index = 0;
    } else if (index >= questionCount) {
      index = questionCount - 1;
    }
    await _attemptStore.write(
      QuizAttemptRecord(
        uid: uid,
        attemptId: attemptId,
        quizId: widget.quizId,
        quizType: widget.quizType,
        questionCount: questionCount,
        lastViewedIndex: index,
      ),
    );
  }

  bool _isQuestionValid(
    assessment.QuizQuestion question, {
    required int questionCount,
    required int expectedIndex,
  }) {
    if (questionCount <= 0 ||
        question.questionIndex != expectedIndex ||
        expectedIndex < 0 ||
        expectedIndex >= questionCount ||
        question.questionId.trim().isEmpty) {
      return false;
    }
    if (question.type != 'mcq' && question.type != 'true_false') {
      return false;
    }
    if (question.options.length < 2) {
      return false;
    }
    final optionIds = <String>{};
    for (final option in question.options) {
      final id = option.optionId;
      if (id.trim().isEmpty || !optionIds.add(id)) {
        return false;
      }
    }
    return true;
  }

  bool _hasOption(assessment.QuizQuestion question, String optionId) {
    return question.options.any((option) => option.optionId == optionId);
  }

  void _applyQuestionAndTimer(
    assessment.QuizQuestion question,
    assessment.AcknowledgedAnswer? acknowledged,
    DateTime deadlineAt,
    DateTime? serverDate, {
    required bool preserveUnsavedSelection,
  }) {
    final oldQuestionId = _question?.questionId;
    final oldSelected = _selectedOptionId;
    final oldAcknowledged = _acknowledged;
    final oldPending = _pendingSave;
    final oldSaveFailure = _saveFailure;
    final oldSaveFailureNeedsRefresh = _saveFailureNeedsRefresh;
    final oldSaveNotice = _saveNotice;
    final hadUnsaved =
        oldSelected != null &&
        oldSelected != oldAcknowledged?.selectedOptionId &&
        (_question?.options.any((option) => option.optionId == oldSelected) ??
            false);

    _question = question;
    _acknowledged = acknowledged;
    _questionIndex = question.questionIndex;
    _lastViewedIndex = question.questionIndex;
    _loadingQuestion = false;
    _loadingQuestionIndex = null;
    _questionFailure = null;
    _finishFailure = null;
    _syncFailure = null;
    _syncForExpiry = false;
    _pendingSave = null;
    _saveFailure = null;
    _saveFailureNeedsRefresh = false;
    _saveNotice = null;

    if (_timer == null) {
      _timer = QuizTimer.fromServerResponse(
        deadlineAt: deadlineAt,
        serverDate: serverDate,
        monotonicClock: widget.monotonicClock,
        wallClock: _wallClock,
      );
    } else if (serverDate != null) {
      // Only a server timestamp re-anchors an existing timer. The device wall
      // clock is a documented fallback for the very first anchor only.
      _timer!.reanchor(serverDate);
    }
    _displayTime = QuizTimer.format(_timer!.remaining);

    if (preserveUnsavedSelection &&
        hadUnsaved &&
        oldQuestionId == question.questionId &&
        _hasOption(question, oldSelected)) {
      _selectedOptionId = oldSelected;
      final expectedRevision = acknowledged?.answerRevision ?? 0;
      if (oldPending != null &&
          oldPending.attemptId == _attemptId &&
          oldPending.questionId == question.questionId &&
          oldPending.selectedOptionId == oldSelected &&
          oldPending.expectedRevision == expectedRevision &&
          oldSelected != acknowledged?.selectedOptionId) {
        // Same unsaved request retried after a refresh must reuse its original
        // idempotency key until the user changes the selection.
        _pendingSave = oldPending;
        _saveFailure = oldSaveFailure;
        _saveFailureNeedsRefresh = oldSaveFailureNeedsRefresh;
        _saveNotice = oldSaveNotice;
      }
    } else {
      _selectedOptionId = acknowledged?.selectedOptionId;
    }
  }

  void _reanchorTimer(DateTime? serverDate) {
    final timer = _timer;
    if (timer == null || serverDate == null) {
      if (timer != null) {
        _displayTime = QuizTimer.format(timer.remaining);
      }
      return;
    }
    timer.reanchor(serverDate);
    _displayTime = QuizTimer.format(timer.remaining);
  }

  bool get _isActive =>
      !_loading &&
      _startupFailure == null &&
      _terminalResponse == null &&
      _attemptId != null &&
      _question != null &&
      _timer != null;

  bool get _timerExpired => _timer == null || _timer!.isExpired;

  bool get _hasUnsavedSelection {
    if (_terminalResponse != null || _question == null) {
      return false;
    }
    final selected = _selectedOptionId;
    return selected != null && selected != _acknowledged?.selectedOptionId;
  }

  bool get _isSavedSelection {
    final acknowledged = _acknowledged;
    final selected = _selectedOptionId;
    return acknowledged != null &&
        selected != null &&
        acknowledged.selectedOptionId == selected;
  }

  bool get _isQuestionBusy =>
      _saving ||
      _finishing ||
      _loadingQuestion ||
      _syncInFlight ||
      _syncFailure != null ||
      _questionFailure != null ||
      _finishFailure != null;

  bool get _canInteractWithQuestion {
    return _isActive &&
        !_isQuestionBusy &&
        !_timerExpired &&
        _question != null &&
        _attemptId != null;
  }

  bool get _canSave {
    if (!_canInteractWithQuestion || _saving) {
      return false;
    }
    final question = _question;
    final selected = _selectedOptionId;
    final attemptId = _attemptId;
    if (question == null ||
        selected == null ||
        selected.trim().isEmpty ||
        attemptId == null ||
        attemptId.trim().isEmpty ||
        question.questionId.trim().isEmpty ||
        !_hasOption(question, selected)) {
      return false;
    }
    final failure = _saveFailure;
    if (failure != null &&
        (_saveFailureNeedsRefresh || !_showRetryFor(failure))) {
      // Resolve trust-changing or non-retryable failures through the explicit
      // refresh/retry path (or by choosing a new answer); never blindly resend.
      return false;
    }
    return _hasUnsavedSelection;
  }

  bool get _canFinish {
    return _isActive &&
        !_saving &&
        !_finishing &&
        !_loadingQuestion &&
        !_syncInFlight &&
        _syncFailure == null;
  }

  bool get _canStartFinish => _canFinish && _finishFailure == null;

  Future<void> _refreshAfterFinishFailure() async {
    if (_syncInFlight || _finishing || _terminalResponse != null) {
      return;
    }
    if (_finishFailure != null && mounted) {
      setState(() {
        _finishFailure = null;
      });
    }
    await _syncFromServer(fromExpiry: false);
  }

  void _selectOption(String optionId) {
    if (!_canInteractWithQuestion || _saving) {
      return;
    }
    final question = _question;
    if (question == null ||
        optionId.trim().isEmpty ||
        !_hasOption(question, optionId)) {
      return;
    }
    if (_selectedOptionId == optionId) {
      return;
    }
    _invalidateStatusRequests();
    setState(() {
      _selectedOptionId = optionId;
      _pendingSave = null;
      _saveFailure = null;
      _saveFailureNeedsRefresh = false;
      _saveNotice = null;
    });
  }

  Future<void> _saveCurrent() async {
    if (!_canSave || _saving) {
      return;
    }
    final attemptId = _attemptId;
    final question = _question;
    final selected = _selectedOptionId;
    if (attemptId == null || question == null || selected == null) {
      return;
    }
    if (_timerExpired) {
      unawaited(_syncFromServer(fromExpiry: true));
      return;
    }

    final expectedRevision = _acknowledged?.answerRevision ?? 0;
    var pending = _pendingSave;
    if (pending == null ||
        !pending.matches(
          attemptId: attemptId,
          questionId: question.questionId,
          selectedOptionId: selected,
          expectedRevision: expectedRevision,
        )) {
      pending = _PendingSave(
        attemptId: attemptId,
        questionId: question.questionId,
        selectedOptionId: selected,
        expectedRevision: expectedRevision,
        idempotencyKey: generateIdempotencyKey(),
      );
    }

    _invalidateStatusRequests();
    setState(() {
      _saving = true;
      _pendingSave = pending;
      _saveFailure = null;
      _saveFailureNeedsRefresh = false;
      _saveNotice = null;
    });

    final dated = await _call(
      () => _assessmentApi.saveQuizAnswer(
        attemptId: pending!.attemptId,
        questionId: pending.questionId,
        selectedOptionId: pending.selectedOptionId,
        expectedRevision: pending.expectedRevision,
        idempotencyKey: pending.idempotencyKey,
      ),
    );
    if (!mounted) {
      return;
    }

    final result = dated.value;
    if (result is ApiSuccess<assessment.AnswerSaveResponse>) {
      final response = result.data;
      if (response.attemptId != pending.attemptId ||
          response.questionId != pending.questionId ||
          response.selectedOptionId != pending.selectedOptionId ||
          response.answerRevision != pending.expectedRevision + 1) {
        setState(() {
          _saving = false;
          _reanchorTimer(dated.serverDate);
          _saveFailure = const ApiFailure(
            'UNEXPECTED_RESPONSE',
            'Unexpected response from the backend.',
            200,
          );
          _saveFailureNeedsRefresh = true;
        });
        return;
      }

      setState(() {
        _saving = false;
        _reanchorTimer(dated.serverDate);
        _acknowledged = assessment.AcknowledgedAnswer(
          selectedOptionId: response.selectedOptionId,
          answerRevision: response.answerRevision,
          savedAt: response.savedAt,
        );
        _selectedOptionId = response.selectedOptionId;
        _pendingSave = null;
        _saveFailure = null;
        _saveFailureNeedsRefresh = false;
        _saveNotice = null;
      });
      return;
    }

    if (result is ApiFailure) {
      if (result.code == 'ANSWER_REVISION_CONFLICT' ||
          result.code == 'STATE_CONFLICT') {
        final showNotice = result.code == 'ANSWER_REVISION_CONFLICT';
        setState(() {
          _saving = false;
          _pendingSave = null;
          _reanchorTimer(dated.serverDate);
        });
        await _refreshQuestionAfterConflict(showRevisionNotice: showNotice);
        return;
      }

      setState(() {
        _saving = false;
        _reanchorTimer(dated.serverDate);
        _saveFailure = result;
        _saveFailureNeedsRefresh = false;
        _saveNotice = null;
      });
    }
  }

  Future<void> _refreshQuestionAfterConflict({
    required bool showRevisionNotice,
  }) async {
    if (_terminalResponse != null || _syncInFlight || _finishing) {
      return;
    }
    final index = _question?.questionIndex ?? _questionIndex;
    final generation = _beginStatusRequest();
    final dated = await _call(
      () => _assessmentApi.getQuizStatus(
        quizId: widget.quizId,
        questionIndex: '$index',
      ),
    );
    if (!_isCurrentStatusRequest(generation)) {
      return;
    }

    final result = dated.value;
    if (result is ApiSuccess<assessment.QuizStatusResponse>) {
      final status = result.data;
      if (status.quizId != widget.quizId || status.attemptId != _attemptId) {
        setState(() {
          _saveFailure = const ApiFailure(
            'UNEXPECTED_RESPONSE',
            'Unexpected response from the backend.',
            200,
          );
          _saveFailureNeedsRefresh = true;
        });
        return;
      }

      if (status.status == 'active') {
        if (!_isQuestionValid(
          status.question,
          questionCount: _questionCount,
          expectedIndex: index,
        )) {
          setState(() {
            _saveFailure = const ApiFailure(
              'UNEXPECTED_RESPONSE',
              'Unexpected response from the backend.',
              200,
            );
            _saveFailureNeedsRefresh = true;
          });
          return;
        }
        setState(() {
          _applyQuestionAndTimer(
            status.question,
            status.acknowledgedAnswer,
            status.deadlineAt,
            dated.serverDate,
            preserveUnsavedSelection: false,
          );
          if (showRevisionNotice) {
            _saveNotice = _SaveNotice.revisionConflict;
          }
        });
        unawaited(_persistRecovery());
        if (_timerExpired && _expiryTriggerArmed) {
          _expiryTriggerArmed = false;
          unawaited(_syncFromServer(fromExpiry: true));
        }
        return;
      }

      if (status.status == 'expired' || status.status == 'finalized') {
        setState(() {
          _saveFailure = null;
          _saveFailureNeedsRefresh = false;
        });
        await _finishActiveAttempt();
        return;
      }

      setState(() {
        _saveFailure = const ApiFailure(
          'UNEXPECTED_RESPONSE',
          'Unexpected response from the backend.',
          200,
        );
        _saveFailureNeedsRefresh = true;
      });
      return;
    }

    if (result is ApiFailure) {
      if (result.code == 'STATE_CONFLICT') {
        setState(() {
          _saveFailure = null;
          _saveFailureNeedsRefresh = false;
          _reanchorTimer(dated.serverDate);
        });
        await _finishActiveAttempt();
        return;
      }
      setState(() {
        _reanchorTimer(dated.serverDate);
        _saveFailure = result;
        _saveFailureNeedsRefresh = true;
      });
    }
  }

  Future<void> _goToQuestion(
    int index, {
    bool skipUnsavedConfirmation = false,
  }) async {
    if (!_isActive ||
        _saving ||
        _finishing ||
        _loadingQuestion ||
        _syncInFlight) {
      return;
    }
    if (index < 0 || index >= _questionCount || index == _questionIndex) {
      return;
    }

    if (!skipUnsavedConfirmation && _hasUnsavedSelection) {
      final discard = await _showDiscardSelectionDialog();
      if (!discard || !mounted) {
        return;
      }
      if (!_isActive ||
          _finishing ||
          _loadingQuestion ||
          _syncInFlight ||
          _syncFailure != null) {
        return;
      }
      setState(() {
        _selectedOptionId = _acknowledged?.selectedOptionId;
        _pendingSave = null;
        _saveFailure = null;
        _saveFailureNeedsRefresh = false;
        _saveNotice = null;
      });
    }

    setState(() {
      _loadingQuestion = true;
      _loadingQuestionIndex = index;
      _questionFailure = null;
      _saveNotice = null;
    });

    final generation = _beginStatusRequest();
    final dated = await _call(
      () => _assessmentApi.getQuizStatus(
        quizId: widget.quizId,
        questionIndex: '$index',
      ),
    );
    if (!_isCurrentStatusRequest(generation)) {
      return;
    }

    final result = dated.value;
    if (result is ApiSuccess<assessment.QuizStatusResponse>) {
      final status = result.data;
      if (status.quizId != widget.quizId || status.attemptId != _attemptId) {
        setState(() {
          _loadingQuestion = false;
          _questionFailure = const ApiFailure(
            'UNEXPECTED_RESPONSE',
            'Unexpected response from the backend.',
            200,
          );
        });
        return;
      }

      if (status.status == 'active') {
        if (status.question.questionIndex != index ||
            !_isQuestionValid(
              status.question,
              questionCount: _questionCount,
              expectedIndex: index,
            )) {
          setState(() {
            _loadingQuestion = false;
            _questionFailure = const ApiFailure(
              'UNEXPECTED_RESPONSE',
              'Unexpected response from the backend.',
              200,
            );
          });
          return;
        }
        setState(() {
          _applyQuestionAndTimer(
            status.question,
            status.acknowledgedAnswer,
            status.deadlineAt,
            dated.serverDate,
            preserveUnsavedSelection: false,
          );
        });
        _expiryTriggerArmed = !_timerExpired;
        unawaited(_persistRecovery());
        if (_timerExpired) {
          unawaited(_syncFromServer(fromExpiry: true));
        }
        return;
      }

      if (status.status == 'expired' || status.status == 'finalized') {
        setState(() {
          _loadingQuestion = false;
          _questionFailure = null;
        });
        await _finishActiveAttempt();
        return;
      }

      setState(() {
        _loadingQuestion = false;
        _questionFailure = const ApiFailure(
          'UNEXPECTED_RESPONSE',
          'Unexpected response from the backend.',
          200,
        );
      });
      return;
    }

    if (result is ApiFailure) {
      if (result.code == 'STATE_CONFLICT') {
        setState(() {
          _loadingQuestion = false;
          _questionFailure = null;
          _reanchorTimer(dated.serverDate);
        });
        await _finishActiveAttempt();
        return;
      }
      setState(() {
        _loadingQuestion = false;
        _reanchorTimer(dated.serverDate);
        _questionFailure = result;
      });
    }
  }

  Future<void> _requestFinish({bool skipUnsavedConfirmation = false}) async {
    if (!_canFinish) {
      return;
    }
    if (!skipUnsavedConfirmation && _hasUnsavedSelection) {
      final discard = await _showFinishUnsavedDialog();
      if (!discard || !mounted) {
        return;
      }
    }
    await _finishActiveAttempt();
  }

  Future<void> _finishActiveAttempt() async {
    if (_finishing || _terminalResponse != null) {
      return;
    }
    final attemptId = _attemptId;
    if (attemptId == null || attemptId.trim().isEmpty) {
      return;
    }
    _invalidateStatusRequests();
    final key = _finishIdempotencyKey ??= generateIdempotencyKey();

    if (mounted) {
      setState(() {
        _finishing = true;
        _finishFailure = null;
        _syncInFlight = false;
        _syncFailure = null;
        _saveFailure = null;
        _saveFailureNeedsRefresh = false;
      });
    }

    final dated = await _call(
      () =>
          _assessmentApi.finishQuiz(attemptId: attemptId, idempotencyKey: key),
    );
    if (!mounted) {
      return;
    }

    final result = dated.value;
    if (result is ApiSuccess<assessment.FinishQuizResponse>) {
      if (!_isValidTerminal(result.data, attemptId: attemptId)) {
        setState(() {
          _finishing = false;
          _finishFailure = const ApiFailure(
            'UNEXPECTED_RESPONSE',
            'Unexpected response from the backend.',
            200,
          );
        });
        return;
      }
      await _handleTerminalSuccess(result.data);
      return;
    }

    if (result is ApiFailure) {
      setState(() {
        _finishing = false;
        _finishFailure = result;
      });
    }
  }

  bool _isValidTerminal(
    assessment.FinishQuizResponse response, {
    required String attemptId,
  }) {
    return response.attemptId == attemptId &&
        response.quizId == widget.quizId &&
        (response.status == 'finalized' || response.status == 'expired');
  }

  Future<void> _handleTerminalSuccess(
    assessment.FinishQuizResponse response,
  ) async {
    _invalidateStatusRequests();
    _stopTicker();
    final uid = _uid;
    if (uid != null && uid.trim().isNotEmpty) {
      await _attemptStore.clear(uid: uid, quizId: widget.quizId);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _timer = null;
      _displayTime = '00:00';
      _terminalResponse = response;
      _loading = false;
      _startupFailure = null;
      _finishing = false;
      _finishFailure = null;
      _saving = false;
      _loadingQuestion = false;
      _questionFailure = null;
      _syncInFlight = false;
      _syncFailure = null;
      _saveFailure = null;
      _saveFailureNeedsRefresh = false;
      _saveNotice = null;
    });
    if (!_terminalNotified) {
      _terminalNotified = true;
      widget.onFinished?.call(response);
    }
  }

  Future<void> _syncFromServer({required bool fromExpiry}) async {
    if (_syncInFlight ||
        _terminalResponse != null ||
        _loading ||
        _finishing ||
        _loadingQuestion ||
        _attemptId == null) {
      return;
    }
    if (mounted) {
      setState(() {
        _syncInFlight = true;
        _syncForExpiry = fromExpiry;
        _syncFailure = null;
        _finishFailure = null;
      });
    }

    final index = _question?.questionIndex ?? _questionIndex;
    final generation = _beginStatusRequest();
    final dated = await _call(
      () => _assessmentApi.getQuizStatus(
        quizId: widget.quizId,
        questionIndex: '$index',
      ),
    );
    if (!_isCurrentStatusRequest(generation)) {
      return;
    }

    final result = dated.value;
    if (result is ApiSuccess<assessment.QuizStatusResponse>) {
      final status = result.data;
      if (status.quizId != widget.quizId || status.attemptId != _attemptId) {
        await _clearAndStartFresh();
        return;
      }

      if (status.status == 'active') {
        if (!_isQuestionValid(
          status.question,
          questionCount: _questionCount,
          expectedIndex: index,
        )) {
          setState(() {
            _syncInFlight = false;
            _syncFailure = const ApiFailure(
              'UNEXPECTED_RESPONSE',
              'Unexpected response from the backend.',
              200,
            );
            _syncForExpiry = fromExpiry;
          });
          return;
        }
        setState(() {
          _syncInFlight = false;
          _syncForExpiry = false;
          _syncFailure = null;
          _applyQuestionAndTimer(
            status.question,
            status.acknowledgedAnswer,
            status.deadlineAt,
            dated.serverDate,
            preserveUnsavedSelection: true,
          );
        });
        unawaited(_persistRecovery());
        if (!_timerExpired) {
          _expiryTriggerArmed = true;
        }
        _ensureTicker();
        return;
      }

      if (status.status == 'expired' || status.status == 'finalized') {
        setState(() {
          _syncInFlight = false;
          _syncForExpiry = false;
          _syncFailure = null;
        });
        await _finishActiveAttempt();
        return;
      }

      setState(() {
        _syncInFlight = false;
        _syncForExpiry = fromExpiry;
        _syncFailure = const ApiFailure(
          'UNEXPECTED_RESPONSE',
          'Unexpected response from the backend.',
          200,
        );
      });
      return;
    }

    if (result is ApiFailure) {
      if (result.code == 'STATE_CONFLICT') {
        setState(() {
          _syncInFlight = false;
          _syncForExpiry = false;
          _syncFailure = null;
        });
        await _finishActiveAttempt();
        return;
      }
      if (result.code == 'NOT_FOUND' || result.code == 'INVALID_REQUEST') {
        await _clearAndStartFresh();
        return;
      }
      setState(() {
        _syncInFlight = false;
        _syncForExpiry = fromExpiry;
        _syncFailure = result;
        _reanchorTimer(dated.serverDate);
      });
    }
  }

  void _ensureTicker() {
    _ticker ??= Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _onTick(),
    );
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _onTick() {
    if (!mounted || _terminalResponse != null) {
      return;
    }
    final timer = _timer;
    if (timer == null) {
      return;
    }

    final remaining = timer.remaining;
    final formatted = QuizTimer.format(remaining);
    if (formatted != _displayTime) {
      setState(() {
        _displayTime = formatted;
      });
    }

    if (remaining <= Duration.zero) {
      if (_expiryTriggerArmed &&
          !_syncInFlight &&
          !_loadingQuestion &&
          _syncFailure == null &&
          _finishFailure == null &&
          !_finishing &&
          !_saving &&
          _attemptId != null) {
        _expiryTriggerArmed = false;
        unawaited(_syncFromServer(fromExpiry: true));
      }
      return;
    }

    if (_syncFailure == null && !_syncInFlight) {
      _expiryTriggerArmed = true;
    }
  }

  Future<bool> _showDiscardSelectionDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Text(
            l10n.quizDiscardSelectionTitle,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          content: Text(
            l10n.quizDiscardSelectionBody,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                l10n.quizStay,
                style: const TextStyle(color: Color(0xFF0284C7)),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                l10n.quizDiscard,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  Future<bool> _showFinishUnsavedDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Text(
            l10n.quizFinishUnsavedTitle,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          content: Text(
            l10n.quizFinishUnsavedBody,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                l10n.quizStay,
                style: const TextStyle(color: Color(0xFF0284C7)),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                l10n.quizFinishWithoutSaving,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  Future<void> _exitScreen() async {
    final hadUnsaved = _hasUnsavedSelection;
    if (hadUnsaved) {
      final discard = await _showDiscardSelectionDialog();
      if (!discard || !mounted) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    if (hadUnsaved) {
      setState(() {
        _allowPop = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pop();
        }
      });
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _startupRetry() async {
    await _initialize();
  }

  String _errorMessage(ApiFailure failure, AppLocalizations l10n) {
    switch (failure.code) {
      case 'NETWORK_ERROR':
        return l10n.quizErrorNetwork;
      case 'NETWORK_TIMEOUT':
        return l10n.quizErrorTimeout;
      case 'UNAUTHENTICATED':
        return l10n.quizErrorUnauthenticated;
      case 'INVALID_TOKEN':
        return l10n.quizErrorInvalidToken;
      case 'FORBIDDEN':
        return l10n.quizErrorForbidden;
      case 'NOT_FOUND':
        return l10n.quizErrorNotFound;
      case 'STATE_CONFLICT':
        return l10n.quizErrorConflict;
      case 'COOLDOWN_ACTIVE':
        return l10n.quizErrorCooldown;
      case 'ANSWER_REVISION_CONFLICT':
        return l10n.quizErrorRevisionConflict;
      case 'IDEMPOTENCY_KEY_CONFLICT':
        return l10n.quizErrorIdempotencyConflict;
      case 'SERVICE_UNAVAILABLE':
        return l10n.quizErrorServiceUnavailable;
      case 'INVALID_REQUEST':
        return l10n.quizErrorInvalidRequest;
      case 'UNEXPECTED_RESPONSE':
        return l10n.quizErrorUnexpectedResponse;
      case 'MISSING_QUIZ_ID':
        return l10n.quizUnavailableIdentifier;
      default:
        return l10n.quizErrorGeneric;
    }
  }

  bool _showRetryFor(ApiFailure failure) {
    return failure.isRetryable || failure.code == 'UNEXPECTED_RESPONSE';
  }

  String _resolveText(assessment.LocalizedText text, String languageCode) {
    if (languageCode == 'ar' && text.ar.trim().isNotEmpty) {
      return text.ar;
    }
    if (text.en.trim().isNotEmpty) {
      return text.en;
    }
    return text.ar;
  }

  String _screenTitle(AppLocalizations l10n) {
    final custom = widget.quizTitle?.trim();
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }
    return widget.quizType == QuizType.lesson
        ? l10n.lessonQuizTitle
        : l10n.finalQuizTitle;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final languageCode = Localizations.localeOf(context).languageCode;
    final isArabic = languageCode == 'ar';

    final terminal = _terminalResponse;
    if (terminal != null) {
      return QuizResultScreen(
        response: terminal,
        quizTitle: _screenTitle(l10n),
        onBack: _exitScreen,
      );
    }

    return PopScope(
      canPop: _allowPop || !_hasUnsavedSelection,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        unawaited(_exitScreen());
      },
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          backgroundColor: const Color(0xFF0F172A),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        key: const ValueKey('quiz-back-button'),
                        onPressed: _exitScreen,
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          _screenTitle(l10n),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (_isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (_timerExpired
                                        ? Colors.red
                                        : const Color(0xFF0284C7))
                                    .withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            l10n.quizTimeRemaining(_displayTime),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _timerExpired
                                  ? Colors.redAccent
                                  : const Color(0xFF7DD3FC),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(child: _buildBody(context, languageCode, l10n)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    String languageCode,
    AppLocalizations l10n,
  ) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF0284C7)),
            const SizedBox(height: 14),
            Text(
              l10n.quizLoading,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      );
    }
    final startupFailure = _startupFailure;
    if (startupFailure != null) {
      return _buildStartupError(l10n, startupFailure);
    }
    return _buildActive(context, languageCode, l10n);
  }

  Widget _buildStartupError(AppLocalizations l10n, ApiFailure failure) {
    final retryable = _showRetryFor(failure);
    final offline =
        failure.code == 'NETWORK_ERROR' ||
        failure.code == 'NETWORK_TIMEOUT' ||
        failure.code == 'SERVICE_UNAVAILABLE';
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.cloud_off_outlined : Icons.error_outline,
              color: Colors.grey,
              size: 32,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage(failure, l10n),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
                height: 1.5,
              ),
            ),
            if (offline) ...[
              const SizedBox(height: 8),
              Text(
                l10n.quizConnectionRequired,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.orange,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  key: const ValueKey('quiz-startup-back-button'),
                  onPressed: _exitScreen,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF1E293B)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    l10n.quizBack,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
                if (retryable) ...[
                  const SizedBox(width: 10),
                  ElevatedButton(
                    key: const ValueKey('quiz-startup-retry-button'),
                    onPressed: _initializing ? null : _startupRetry,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      l10n.retry,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActive(
    BuildContext context,
    String languageCode,
    AppLocalizations l10n,
  ) {
    final question = _question;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_questionCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                l10n.quizQuestionProgress(
                  (_questionIndex + 1).clamp(1, _questionCount),
                  _questionCount,
                ),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF7DD3FC),
                ),
              ),
            ),
          const SizedBox(height: 12),
          if (_syncInFlight)
            _buildInfoBanner(
              icon: Icons.sync,
              color: const Color(0xFF0284C7),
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
                  Expanded(
                    child: Text(
                      l10n.quizVerifyingStatus,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF7DD3FC),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_syncFailure != null) ...[
            _buildSyncFailure(l10n, _syncFailure!),
            const SizedBox(height: 12),
          ],
          if (_finishFailure != null) ...[
            _buildFinishFailure(l10n, _finishFailure!),
            const SizedBox(height: 12),
          ],
          if (_loadingQuestion)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Color(0xFF0284C7)),
                    const SizedBox(height: 12),
                    Text(
                      l10n.quizLoadingQuestion,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else if (_questionFailure != null)
            _buildQuestionFailure(l10n, _questionFailure!)
          else if (question != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    question.type == 'true_false'
                        ? l10n.quizTypeTrueFalse
                        : l10n.quizTypeMultipleChoice,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0284C7),
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _resolveText(question.prompt, languageCode),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final option in question.options) ...[
                    _buildOptionTile(
                      option,
                      languageCode,
                      selected: _selectedOptionId == option.optionId,
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 8),
                  _buildAnswerArea(l10n),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('quiz-previous-button'),
                    onPressed:
                        !_isQuestionBusy && _questionIndex > 0 && !_finishing
                        ? () => _goToQuestion(_questionIndex - 1)
                        : null,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF1E293B)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      l10n.quizPrevious,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('quiz-next-button'),
                    onPressed:
                        !_isQuestionBusy &&
                            _questionIndex < _questionCount - 1 &&
                            !_finishing
                        ? () => _goToQuestion(_questionIndex + 1)
                        : null,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF1E293B)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      l10n.quizNext,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                key: const ValueKey('quiz-finish-button'),
                onPressed: _canStartFinish ? _requestFinish : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  disabledBackgroundColor: const Color(0xFF0284C7)
                      .withValues(alpha: 0.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_finishing) ...[
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      _finishing ? l10n.quizFinishing : l10n.quizFinish,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoBanner({
    required IconData icon,
    required Color color,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildSyncFailure(AppLocalizations l10n, ApiFailure failure) {
    final retryable = _showRetryFor(failure);
    final connectionRequired =
        failure.isRetryable || failure.code == 'NETWORK_TIMEOUT';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                connectionRequired
                    ? Icons.cloud_off_outlined
                    : Icons.error_outline,
                color: Colors.orange,
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      connectionRequired
                          ? l10n.quizConnectionRequired
                          : l10n.quizErrorGeneric,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _errorMessage(failure, l10n),
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (retryable) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: ElevatedButton(
                key: const ValueKey('quiz-retry-sync-button'),
                onPressed: _syncInFlight
                    ? null
                    : () => _syncFromServer(fromExpiry: _syncForExpiry),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  l10n.retry,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: OutlinedButton(
                key: const ValueKey('quiz-refresh-sync-button'),
                onPressed: _syncInFlight
                    ? null
                    : () => _syncFromServer(fromExpiry: _syncForExpiry),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF0284C7)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  l10n.quizRefreshStatus,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF0284C7),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFinishFailure(AppLocalizations l10n, ApiFailure failure) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _errorMessage(failure, l10n),
            style: const TextStyle(
              fontSize: 11,
              color: Colors.redAccent,
              height: 1.4,
            ),
          ),
          if (_showRetryFor(failure)) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: ElevatedButton(
                key: const ValueKey('quiz-retry-finish-button'),
                onPressed: _finishing
                    ? null
                    : () => _requestFinish(skipUnsavedConfirmation: true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  l10n.retry,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: OutlinedButton(
                key: const ValueKey('quiz-refresh-finish-button'),
                onPressed: _finishing ? null : _refreshAfterFinishFailure,
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF0284C7)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  l10n.quizRefreshStatus,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF0284C7),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestionFailure(AppLocalizations l10n, ApiFailure failure) {
    final retryable = _showRetryFor(failure);
    final target = _loadingQuestionIndex ?? _questionIndex;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _errorMessage(failure, l10n),
            style: const TextStyle(
              fontSize: 12,
              color: Colors.redAccent,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _loadingQuestion
                      ? null
                      : () {
                          setState(() {
                            _questionFailure = null;
                            _loadingQuestionIndex = null;
                          });
                        },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF1E293B)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    l10n.quizStay,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
              if (retryable) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    key: const ValueKey('quiz-retry-question-button'),
                    onPressed: _loadingQuestion
                        ? null
                        : () => _goToQuestion(
                            target,
                            skipUnsavedConfirmation: true,
                          ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      l10n.retry,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOptionTile(
    assessment.QuizOption option,
    String languageCode, {
    required bool selected,
  }) {
    final canSelect = _canInteractWithQuestion && !_saving;
    final optionText = _resolveText(option.text, languageCode);
    return InkWell(
      key: ValueKey('quiz-option-${option.optionId}'),
      borderRadius: BorderRadius.circular(10),
      onTap: canSelect && option.optionId.trim().isNotEmpty
          ? () => _selectOption(option.optionId)
          : null,
      child: Opacity(
        opacity: canSelect ? 1 : 0.6,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF0284C7).withValues(alpha: 0.2)
                : const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? const Color(0xFF0284C7)
                  : const Color(0xFF1E293B),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF0284C7)
                      : const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  option.optionId.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  optionText,
                  style: TextStyle(
                    fontSize: 12,
                    color: selected ? Colors.white : Colors.grey[300],
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnswerArea(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_saveNotice == _SaveNotice.revisionConflict)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _buildInfoBanner(
              icon: Icons.info_outline,
              color: const Color(0xFF0284C7),
              child: Text(
                l10n.quizErrorRevisionConflict,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF7DD3FC),
                  height: 1.4,
                ),
              ),
            ),
          ),
        if (_saveFailure != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
            ),
            child: Text(
              _errorMessage(_saveFailure!, l10n),
              style: const TextStyle(
                fontSize: 11,
                color: Colors.redAccent,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_showRetryFor(_saveFailure!))
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton(
                key: const ValueKey('quiz-retry-save-button'),
                onPressed: _saving
                    ? null
                    : () {
                        if (_saveFailureNeedsRefresh) {
                          unawaited(
                            _refreshQuestionAfterConflict(
                              showRevisionNotice: false,
                            ),
                          );
                        } else {
                          unawaited(_saveCurrent());
                        }
                      },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF0284C7)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  l10n.retry,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF0284C7),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton(
                key: const ValueKey('quiz-refresh-save-button'),
                onPressed: _saving
                    ? null
                    : () => unawaited(
                        _refreshQuestionAfterConflict(
                          showRevisionNotice: false,
                        ),
                      ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF0284C7)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  l10n.quizRefreshStatus,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF0284C7),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (_saving)
          _buildSaveButton(
            label: l10n.quizSavingAnswer,
            onPressed: null,
            showProgress: true,
          )
        else if (_isSavedSelection)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  color: Colors.green,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.quizAnswerSaved,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                ),
              ],
            ),
          )
        else ...[
          if (_hasUnsavedSelection)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                l10n.quizUnsavedSelection,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.grey,
                  height: 1.4,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                l10n.quizChooseAnswer,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.grey,
                  height: 1.4,
                ),
              ),
            ),
          _buildSaveButton(
            label: l10n.quizSaveAnswer,
            onPressed: _canSave ? _saveCurrent : null,
            showProgress: false,
          ),
        ],
      ],
    );
  }

  Widget _buildSaveButton({
    required String label,
    required VoidCallback? onPressed,
    required bool showProgress,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 42,
      child: ElevatedButton(
        key: const ValueKey('quiz-save-button'),
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0284C7),
          disabledBackgroundColor: const Color(0xFF0284C7)
              .withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showProgress) ...[
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
