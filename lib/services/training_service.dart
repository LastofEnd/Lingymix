import 'dart:convert';
import 'dart:math';
import '../data/db.dart';
import '../i18n/app_i18n.dart';
import '../models/enums.dart';
import '../models/item.dart';
import '../repos/items_repo.dart';
import '../repos/achievements_repo.dart';

class TrainingSetup {
  final ExerciseType type;
  final String langCode;
  final String topic;
  final bool randomInfinite;
  final int? tasksCount;
  final int? timeLimitSessionSec;
  final int? timeLimitTaskSec;

  final bool showOriginal;
  final bool showReadingUa;
  final bool showTranslationUa;

  final AskMode ask;
  final TrainingMode mode;

  TrainingSetup({
    required this.type,
    required this.langCode,
    required this.topic,
    required this.randomInfinite,
    required this.tasksCount,
    required this.timeLimitSessionSec,
    required this.timeLimitTaskSec,
    required this.showOriginal,
    required this.showReadingUa,
    required this.showTranslationUa,
    required this.ask,
    required this.mode,
  });

  Map<String, Object?> toJson() {
    return {
      'type': type.name,
      'lang': langCode,
      'topic': topic,
      'randomInfinite': randomInfinite,
      'tasksCount': tasksCount,
      'timeLimitSessionSec': timeLimitSessionSec,
      'timeLimitTaskSec': timeLimitTaskSec,
      'showOriginal': showOriginal,
      'showReadingUa': showReadingUa,
      'showTranslationUa': showTranslationUa,
      'ask': ask.name,
      'mode': mode.name,
    };
  }

  static TrainingSetup fromJson(Map<String, Object?> m) {
    final modeStr = (m['mode'] as String?) ?? TrainingMode.normal.name;
    return TrainingSetup(
      type: ExerciseType.values.byName((m['type'] as String)),
      langCode: (m['lang'] as String),
      topic: (m['topic'] as String),
      randomInfinite: (m['randomInfinite'] as bool?) ?? false,
      tasksCount: (m['tasksCount'] as int?),
      timeLimitSessionSec: (m['timeLimitSessionSec'] as int?),
      timeLimitTaskSec: (m['timeLimitTaskSec'] as int?),
      showOriginal: (m['showOriginal'] as bool?) ?? true,
      showReadingUa: (m['showReadingUa'] as bool?) ?? true,
      showTranslationUa: (m['showTranslationUa'] as bool?) ?? true,
      ask: AskMode.values.byName(((m['ask'] as String?) ?? AskMode.writeOriginal.name)),
      mode: TrainingMode.values.byName(modeStr),
    );
  }
}

class TrainingTaskView {
  final Item item;
  final String shownText;

  TrainingTaskView({
    required this.item,
    required this.shownText,
  });
}

class CheckResult {
  final bool isCorrect;
  final bool hasSoftMismatch;
  final String expectedShown;
  final int mistakes;
  final int scoreDelta;
  final String normUser;
  final String normExpected;

  CheckResult({
    required this.isCorrect,
    required this.hasSoftMismatch,
    required this.expectedShown,
    required this.mistakes,
    required this.scoreDelta,
    required this.normUser,
    required this.normExpected,
  });
}

class TrainingService {
  TrainingService._();
  static final TrainingService instance = TrainingService._();

  final _rng = Random();

  bool _isDisabled(Item it) {
    final m = it.meta();
    return (m['disabled'] == true) || (m['disabled']?.toString() == 'true');
  }

  String _langCode(String code) {
    final c = code.trim();
    if (c.isEmpty) return '??';
    return c.toUpperCase();
  }

  String _extractGapAnswer(String s) {
    final a = s.indexOf('**');
    if (a < 0) return '';
    final b = s.indexOf('**', a + 2);
    if (b < 0) return '';
    return s.substring(a + 2, b).trim();
  }

  String _gapToBlanks(String s) {
    final a = s.indexOf('**');
    if (a < 0) return s;
    final b = s.indexOf('**', a + 2);
    if (b < 0) return s;
    final inside = s.substring(a + 2, b);
    final blanks = '_' * max(3, inside.trim().length);
    return s.substring(0, a) + blanks + s.substring(b + 2);
  }

  String langCodePublic(String code) => _langCode(code);
  String extractGapAnswerPublic(String s) => _extractGapAnswer(s);
  String gapToBlanksPublic(String s) => _gapToBlanks(s);

  static const _apostrophes = {"'", "`", "’", "ʼ", "´", "ˈ"};
  static const _dashes = {"-", "–", "—"};

  bool _isApostrophe(String ch) => _apostrophes.contains(ch);
  bool _isDash(String ch) => _dashes.contains(ch);

  bool _isOptionalPunct(String ch) {
    return ch == ',' || ch == '.' || ch == '?' || ch == '!' || ch == '…';
  }

  String _normalizeApostrophes(String s) {
    if (s.isEmpty) return s;
    final b = StringBuffer();
    for (final rune in s.runes) {
      final ch = String.fromCharCode(rune);
      if (_isApostrophe(ch)) {
        b.write("'");
      } else {
        b.write(ch);
      }
    }
    return b.toString();
  }

  String _normalizeDashes(String s) {
    if (s.isEmpty) return s;
    final b = StringBuffer();
    for (final rune in s.runes) {
      final ch = String.fromCharCode(rune);
      if (_isDash(ch)) {
        b.write('-');
      } else {
        b.write(ch);
      }
    }
    return b.toString();
  }

  String _normalizeEllipsis(String s) {
    if (s.isEmpty) return s;
    return s.replaceAll(RegExp(r'\.\.\.'), '…');
  }

  String _norm(String s, {required bool ignoreCase, required bool collapseSpaces}) {
    var t = s.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    t = _normalizeApostrophes(t);
    t = _normalizeDashes(t);
    t = _normalizeEllipsis(t);
    t = t.replaceAll(RegExp(r'\s'), ' ');
    t = t.trim();
    if (collapseSpaces) {
      t = t.replaceAll(RegExp(r' +'), ' ');
    }
    if (ignoreCase) t = t.toLowerCase();
    return t;
  }

  bool _charsEquivalent(String u, String e) {
    if (u == e) return true;
    if (_isApostrophe(u) && _isApostrophe(e)) return true;
    if (_isDash(u) && _isDash(e)) return true;
    return false;
  }

  ({int mistakes, int matches, int soft}) _compareWithRules(String user, String expected) {
    var i = 0;
    var j = 0;
    var mistakes = 0;
    var matches = 0;
    var soft = 0;

    while (i < user.length || j < expected.length) {
      final hasU = i < user.length;
      final hasE = j < expected.length;

      final uc = hasU ? user[i] : '';
      final ec = hasE ? expected[j] : '';

      if (hasU && hasE && _charsEquivalent(uc, ec)) {
        matches++;
        i++;
        j++;
        continue;
      }

      if (hasE && _isOptionalPunct(ec)) {
        if (!hasU || !_charsEquivalent(uc, ec)) {
          soft++;
          j++;
          continue;
        }
      }

      if (hasU && _isOptionalPunct(uc)) {
        if (!hasE || !_charsEquivalent(uc, ec)) {
          i++;
          continue;
        }
      }

      if (hasU && hasE) {
        mistakes++;
        i++;
        j++;
        continue;
      }

      if (hasU && !hasE) {
        if (!_isOptionalPunct(uc)) mistakes++;
        i++;
        continue;
      }

      if (!hasU && hasE) {
        if (_isOptionalPunct(ec)) {
          soft++;
        } else {
          mistakes++;
        }
        j++;
        continue;
      }
    }

    return (mistakes: mistakes, matches: matches, soft: soft);
  }

  int _scoreFromMistakes(int mistakes) {
    final s = 10 - (mistakes * 2);
    return s < 0 ? 0 : s;
  }

  Future<int> startSession(TrainingSetup setup) async {
    final d = await AppDb.instance.db;
    final id = await d.insert('sessions', {
      'started_at': DateTime.now().millisecondsSinceEpoch,
      'ended_at': null,
      'lang': setup.langCode,
      'type': setup.type.name,
      'topic': setup.topic,
      'mode': setup.ask.name,
      'score_total': 0,
      'time_limit_session_sec': setup.timeLimitSessionSec,
      'time_limit_task_sec': setup.timeLimitTaskSec,
      'status': SessionStatus.manualEnd.name,
      'settings_json': jsonEncode(setup.toJson()),
    });
    return id;
  }

  Future<void> finishSession({required int sessionId, required int scoreTotal, required SessionStatus status}) async {
    final d = await AppDb.instance.db;
    await d.update(
      'sessions',
      {
        'ended_at': DateTime.now().millisecondsSinceEpoch,
        'score_total': scoreTotal,
        'status': status.name,
      },
      where: 'id=?',
      whereArgs: [sessionId],
    );
  }

  Future<List<Item>> buildFiniteItems(TrainingSetup setup) async {
    final topic = setup.topic;
    final list = await ItemsRepo.instance.listBy(
      setup.langCode,
      setup.type,
      topic: topic == 'ALL' ? null : topic,
    );
    list.removeWhere(_isDisabled);
    if (setup.tasksCount == null) return list;
    final n = setup.tasksCount!;
    if (n <= 0) return [];
    if (list.length <= n) return list;
    list.shuffle(_rng);
    return list.take(n).toList();
  }

  Future<Item?> pickNextRandomUnique({required int sessionId, required TrainingSetup setup}) async {
    final d = await AppDb.instance.db;

    final all = await ItemsRepo.instance.listBy(setup.langCode, setup.type);
    all.removeWhere(_isDisabled);
    if (all.isEmpty) return null;

    final usedRows = await d.query(
      'session_tasks',
      columns: ['item_id'],
      where: 'session_id=?',
      whereArgs: [sessionId],
    );

    final used = usedRows.map((e) => (e['item_id'] as int)).toSet();

    final pool = all.where((it) => it.id != null && !used.contains(it.id!)).toList();
    if (pool.isEmpty) return null;

    return pool[_rng.nextInt(pool.length)];
  }

  TrainingTaskView toView(Item it, TrainingSetup setup) {
    final parts = <String>[];

    if (setup.showOriginal) {
      final orig = setup.type == ExerciseType.gap ? _gapToBlanks(it.prompt) : it.prompt;
      parts.add('${_langCode(setup.langCode)}: $orig');
    }

    if (setup.showReadingUa) {
      final r = (it.readingUa ?? '').trim();
      if (r.isNotEmpty) parts.add(AppI18nController.instance.t('training.readingValue', {'value': r}));
    }

    if (setup.showTranslationUa) {
      final t = (it.translationUa ?? '').trim();
      if (t.isNotEmpty) parts.add(AppI18nController.instance.t('training.translationValue', {'value': t}));
    }

    final shown = parts.isEmpty ? '—' : parts.join('\n');
    return TrainingTaskView(item: it, shownText: shown);
  }

  Future<CheckResult> checkAnswer({
    required String userInput,
    required TrainingTaskView view,
    required AskMode ask,
    required Map<String, bool> appSettings,
  }) async {
    final ignoreCase = appSettings['ignore_case'] ?? true;
    final collapseSpaces = appSettings['collapse_spaces'] ?? true;

    final it = view.item;

    String expected;
    if (ask == AskMode.writeTranslationUa) {
      expected = (it.translationUa ?? '').trim();
    } else if (ask == AskMode.writeReadingUa) {
      expected = (it.readingUa ?? '').trim();
    } else {
      if (it.type == ExerciseType.gap) {
        expected = _extractGapAnswer(it.prompt);
      } else {
        expected = it.prompt.trim();
      }
    }

    final expectedShown = expected.isEmpty ? '—' : expected;

    final e = _norm(expected, ignoreCase: ignoreCase, collapseSpaces: collapseSpaces);
    final u = _norm(userInput, ignoreCase: ignoreCase, collapseSpaces: collapseSpaces);

    if (e.isEmpty) {
      return CheckResult(
        isCorrect: false,
        hasSoftMismatch: false,
        expectedShown: expectedShown,
        mistakes: 0,
        scoreDelta: 0,
        normUser: u,
        normExpected: e,
      );
    }

    final cmp = _compareWithRules(u, e);
    final mistakes = cmp.mistakes;
    final hasSoftMismatch = cmp.soft > 0;
    final ok = mistakes == 0;

    if (u.isEmpty) {
      return CheckResult(
        isCorrect: false,
        hasSoftMismatch: hasSoftMismatch,
        expectedShown: expectedShown,
        mistakes: mistakes,
        scoreDelta: 0,
        normUser: u,
        normExpected: e,
      );
    }

    if (ok) {
      return CheckResult(
        isCorrect: true,
        hasSoftMismatch: hasSoftMismatch,
        expectedShown: expectedShown,
        mistakes: 0,
        scoreDelta: 10,
        normUser: u,
        normExpected: e,
      );
    }

    if (cmp.matches == 0) {
      return CheckResult(
        isCorrect: false,
        hasSoftMismatch: hasSoftMismatch,
        expectedShown: expectedShown,
        mistakes: mistakes,
        scoreDelta: 0,
        normUser: u,
        normExpected: e,
      );
    }

    final scoreDelta = _scoreFromMistakes(mistakes);

    return CheckResult(
      isCorrect: false,
      hasSoftMismatch: hasSoftMismatch,
      expectedShown: expectedShown,
      mistakes: mistakes,
      scoreDelta: scoreDelta,
      normUser: u,
      normExpected: e,
    );
  }

  Future<void> saveTaskResult({
    required int sessionId,
    required Item item,
    required String shownText,
    required String expectedAnswer,
    required String userAnswer,
    required int mistakes,
    required int scoreDelta,
    required int timeSpentMs,
    required bool isCorrect,
  }) async {
    final d = await AppDb.instance.db;
    await d.insert('session_tasks', {
      'session_id': sessionId,
      'item_id': item.id ?? 0,
      'shown_text': shownText,
      'expected_answer': expectedAnswer,
      'user_answer': userAnswer,
      'mistakes_count': mistakes,
      'score_delta': scoreDelta,
      'time_spent_ms': timeSpentMs,
      'is_correct': isCorrect ? 1 : 0,
    });

    await AchievementsRepo.instance.applyTaskOutcome(
      langCode: item.langCode,
      type: item.type,
      topic: item.topic,
      itemId: item.id ?? 0,
      isCorrect: isCorrect,
    );
  }
}