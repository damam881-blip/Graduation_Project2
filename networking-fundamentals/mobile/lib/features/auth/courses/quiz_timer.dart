import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Returns elapsed monotonic time since an arbitrary origin.
///
/// Production uses [createStopwatchMonotonicClock]; tests inject a manual
/// clock so countdown behavior is deterministic.
typedef MonotonicClock = Duration Function();

/// Returns the device wall clock as UTC. Used only as the documented fallback
/// when an assessment response carries no usable HTTP `Date` header.
typedef WallClock = DateTime Function();

/// Creates a monotonic clock backed by [Stopwatch].
MonotonicClock createStopwatchMonotonicClock() {
  final stopwatch = Stopwatch()..start();
  return () => stopwatch.elapsed;
}

/// Zone key used to associate one HTTP response's `Date` header with the quiz
/// request that produced it.
const Object serverDateZoneKey = #quizServerDateZoneKey;

/// Per-request holder for the parsed HTTP `Date` header.
///
/// Each call gets a fresh slot inside its own zone, so concurrent responses
/// cannot overwrite each other's timestamp.
class ServerDateSlot {
  DateTime? _date;

  DateTime? get date => _date;

  void record(DateTime date) {
    _date = date.toUtc();
  }

  void clear() {
    _date = null;
  }
}

/// Value returned together with the response's server timestamp, if present.
class Dated<T> {
  const Dated({required this.value, required this.serverDate});

  final T value;

  /// Parsed HTTP `Date` header of the response, or null when it was missing or
  /// invalid. Callers fall back to the documented local-clock anchor.
  final DateTime? serverDate;
}

/// Runs [action] inside an isolated HTTP-date slot.
///
/// The [ServerDateCapturingClient] decorator reads the slot from the active
/// zone when its corresponding response arrives. Concurrent calls therefore
/// keep their timestamps isolated, even when responses complete out of order.
Future<Dated<T>> runWithServerDate<T>(Future<T> Function() action) async {
  final slot = ServerDateSlot();
  final value = await runZoned(
    action,
    zoneValues: <Object?, Object?>{serverDateZoneKey: slot},
  );
  return Dated<T>(value: value, serverDate: slot.date);
}

/// [http.Client] decorator that parses the case-insensitive HTTP `Date`
/// response header with [HttpDate.parse] and records it in the current
/// request's [ServerDateSlot].
///
/// The wrapped client is passed to [ApiClient] so the shared API foundation
/// needs no signature or header changes. Missing or malformed `Date` headers
/// are ignored safely; `QuizTimer` then uses its documented local-clock
/// fallback until a later server response re-anchors it.
class ServerDateCapturingClient extends http.BaseClient {
  ServerDateCapturingClient([http.Client? inner])
    : _inner = inner ?? http.Client();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    final slot = Zone.current[serverDateZoneKey];
    if (slot is ServerDateSlot) {
      final rawDate = _caseInsensitiveHeader(response.headers, 'date');
      if (rawDate != null) {
        try {
          slot.record(HttpDate.parse(rawDate));
        } catch (_) {
          // Invalid Date header: leave the slot unset so the caller falls back
          // to the local clock without failing the API response.
          slot.clear();
        }
      } else {
        // A later response without a Date header (for example the final leg of
        // an auth retry) must not inherit an earlier response's timestamp.
        slot.clear();
      }
    }
    return response;
  }

  @override
  void close() {
    _inner.close();
  }

  String? _caseInsensitiveHeader(Map<String, String> headers, String name) {
    final target = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) {
        return entry.value;
      }
    }
    return null;
  }
}

/// Monotonic countdown for one server-authored quiz deadline.
///
/// The displayed remaining time is derived from the server `deadlineAt` and a
/// server "now" anchor (the HTTP `Date` header when available). After the
/// initial anchor, only monotonic elapsed time advances the countdown, so a
/// device wall-clock change cannot extend or shorten the quiz.
///
/// When the backend response has no usable `Date` header, the screen passes
/// the device UTC clock as the initial anchor. That fallback is documented and
/// best-effort: a wrong local clock can shift the first display, but later
/// responses re-anchor from the server `Date` header while the deadline itself
/// never moves, pauses, or extends.
class QuizTimer {
  QuizTimer({
    required DateTime deadlineAt,
    required DateTime initialServerNow,
    MonotonicClock? monotonicClock,
  }) : deadlineAt = deadlineAt.toUtc(),
       _monotonicClock = monotonicClock ?? createStopwatchMonotonicClock() {
    reanchor(initialServerNow);
  }

  /// Convenience constructor that applies the documented local-clock fallback
  /// when [serverDate] is null.
  factory QuizTimer.fromServerResponse({
    required DateTime deadlineAt,
    DateTime? serverDate,
    MonotonicClock? monotonicClock,
    WallClock? wallClock,
  }) {
    final fallbackWallClock = wallClock ?? () => DateTime.now().toUtc();
    final anchor = (serverDate ?? fallbackWallClock()).toUtc();
    return QuizTimer(
      deadlineAt: deadlineAt,
      initialServerNow: anchor,
      monotonicClock: monotonicClock,
    );
  }

  /// Server-authoritative deadline. Never modified after construction.
  final DateTime deadlineAt;

  final MonotonicClock _monotonicClock;
  DateTime _anchoredServerNow = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );
  Duration _anchoredElapsed = Duration.zero;

  /// Re-anchors "now" to a server-reported instant without moving [deadlineAt].
  ///
  /// Called for start/status/save responses and on app resume so stale device
  /// time or long background intervals are corrected.
  void reanchor(DateTime serverNow) {
    _anchoredServerNow = serverNow.toUtc();
    _anchoredElapsed = _monotonicClock();
  }

  /// Remaining server time, clamped at zero. Monotonic elapsed time only, so
  /// pausing the app does not pause the deadline.
  Duration get remaining {
    final elapsed = _monotonicClock() - _anchoredElapsed;
    final safeElapsed = elapsed.isNegative ? Duration.zero : elapsed;
    final nowOnServerTimeline = _anchoredServerNow.add(safeElapsed);
    final left = deadlineAt.difference(nowOnServerTimeline);
    return left.isNegative ? Duration.zero : left;
  }

  bool get isExpired => remaining <= Duration.zero;

  /// Formats [remaining] as `MM:SS`, rounding partial seconds up so the display
  /// only shows `00:00` once the monotonic deadline has truly elapsed.
  static String format(Duration remaining) {
    if (remaining <= Duration.zero) {
      return '00:00';
    }
    final totalSeconds = (remaining.inMilliseconds / 1000).ceil();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}
