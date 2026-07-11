import 'dart:convert';
import 'enums.dart';

class Session {
  final int id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String langCode;
  final ExerciseType type;
  final String topic;
  final String? mode;
  final int scoreTotal;
  final int? timeLimitSessionSec;
  final int? timeLimitTaskSec;
  final SessionStatus status;
  final Map<String, Object?> settings;

  Session({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.langCode,
    required this.type,
    required this.topic,
    required this.mode,
    required this.scoreTotal,
    required this.timeLimitSessionSec,
    required this.timeLimitTaskSec,
    required this.status,
    required this.settings,
  });

  String settingsJson() => jsonEncode(settings);

  bool get showOriginal => (settings['showOriginal'] as bool?) ?? true;
  bool get showReadingUa => (settings['showReadingUa'] as bool?) ?? true;
  bool get showTranslationUa => (settings['showTranslationUa'] as bool?) ?? true;

  static Session fromDb(Map<String, Object?> m) {
    final settingsRaw = (m['settings_json'] as String?) ?? '{}';
    Map<String, Object?> settings;
    try {
      final decoded = jsonDecode(settingsRaw);
      settings = (decoded is Map) ? decoded.cast<String, Object?>() : <String, Object?>{};
    } catch (_) {
      settings = <String, Object?>{};
    }

    final statusRaw = (m['status'] as String?) ?? SessionStatus.manualEnd.name;
    SessionStatus st;
    try {
      st = SessionStatus.values.byName(statusRaw);
    } catch (_) {
      st = SessionStatus.manualEnd;
    }

    return Session(
      id: (m['id'] as int),
      startedAt: DateTime.fromMillisecondsSinceEpoch((m['started_at'] as int)),
      endedAt: (m['ended_at'] as int?) != null ? DateTime.fromMillisecondsSinceEpoch((m['ended_at'] as int)) : null,
      langCode: (m['lang'] as String?) ?? 'en',
      type: ExerciseType.values.byName((m['type'] as String)),
      topic: (m['topic'] as String?) ?? '',
      mode: (m['mode'] as String?),
      scoreTotal: (m['score_total'] as int?) ?? 0,
      timeLimitSessionSec: (m['time_limit_session_sec'] as int?),
      timeLimitTaskSec: (m['time_limit_task_sec'] as int?),
      status: st,
      settings: settings,
    );
  }
}

class SessionTask {
  final int id;
  final int sessionId;
  final int itemId;
  final String shownText;
  final String expectedAnswer;
  final String userAnswer;
  final int mistakesCount;
  final int scoreDelta;
  final int timeSpentMs;
  final bool isCorrect;

  SessionTask({
    required this.id,
    required this.sessionId,
    required this.itemId,
    required this.shownText,
    required this.expectedAnswer,
    required this.userAnswer,
    required this.mistakesCount,
    required this.scoreDelta,
    required this.timeSpentMs,
    required this.isCorrect,
  });

  static SessionTask fromDb(Map<String, Object?> m) {
    return SessionTask(
      id: (m['id'] as int),
      sessionId: (m['session_id'] as int),
      itemId: (m['item_id'] as int),
      shownText: (m['shown_text'] as String?) ?? '',
      expectedAnswer: (m['expected_answer'] as String?) ?? '',
      userAnswer: (m['user_answer'] as String?) ?? '',
      mistakesCount: (m['mistakes_count'] as int?) ?? 0,
      scoreDelta: (m['score_delta'] as int?) ?? 0,
      timeSpentMs: (m['time_spent_ms'] as int?) ?? 0,
      isCorrect: ((m['is_correct'] as int?) ?? 0) == 1,
    );
  }
}
