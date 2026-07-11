import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../i18n/app_i18n.dart';
import '../models/session.dart';
import '../models/enums.dart';
import '../repos/sessions_repo.dart';
import '../repos/languages_repo.dart';
import '../services/training_service.dart';
import 'training_result_screen.dart';
import '../repos/settings_repo.dart';

class TrainingRunScreen extends StatefulWidget {
  final int sessionId;
  final TrainingSetup setup;

  const TrainingRunScreen({
    super.key,
    required this.sessionId,
    required this.setup,
  });

  @override
  State<TrainingRunScreen> createState() => _TrainingRunScreenState();
}

class _TrainingRunScreenState extends State<TrainingRunScreen> with TickerProviderStateMixin {
  final _inputCtrl = TextEditingController();

  int _score = 0;
  int _index = 0;
  int? _sessionRemaining;
  int? _taskRemaining;
  Timer? _timer;

  DateTime? _taskStartAt;
  Map<String, bool> _appSettings = {};

  bool _busy = false;
  bool _checked = false;

  bool _wasCorrect = false;
  bool _hasSoftMismatch = false;
  String _expectedShown = '';
  int _mistakes = 0;
  int _lastDelta = 0;

  String _normUser = '';
  String _normExpected = '';

  TrainingTaskView? _current;
  List<TrainingTaskView> _finite = [];
  bool _isFinite = true;
  bool _ended = false;

  bool _memoryPhase = false;
  int _memoryRemaining = 0;

  bool get _isMemory => widget.setup.mode == TrainingMode.memory;

  bool get _hasTaskTimer => widget.setup.timeLimitTaskSec != null;
  bool get _hasSessionTimer => widget.setup.timeLimitTaskSec == null && widget.setup.timeLimitSessionSec != null;

  String _langLabel(String code) {
    final c = code.toLowerCase();
    if (c == 'en') return context.t('training.languageAdverb.en');
    if (c == 'pl') return context.t('training.languageAdverb.pl');
    if (c == 'ua' || c == 'uk') return context.t('training.languageAdverb.uk');
    return code.toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    _appSettings = await SettingsRepo.instance.load();
    _appSettings.putIfAbsent('ignore_case', () => true);
    _appSettings.putIfAbsent('collapse_spaces', () => true);
    final enabled = await LanguagesRepo.instance.listEnabled();
    if (!enabled.any((l) => l.code == widget.setup.langCode)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('training.disabledLanguage'))),
      );
      Navigator.pop(context);
      return;
    }

    _isFinite = !(widget.setup.type == ExerciseType.word && widget.setup.randomInfinite);

    if (_isFinite) {
      final items = await TrainingService.instance.buildFiniteItems(widget.setup);
      _finite = items.map((it) => TrainingService.instance.toView(it, widget.setup)).toList();
      if (_finite.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('training.noRecordsForSettings'))),
        );
        Navigator.pop(context);
        return;
      }
      _current = _finite.first;
    } else {
      final it = await TrainingService.instance.pickNextRandomUnique(sessionId: widget.sessionId, setup: widget.setup);
      if (it == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('training.noWords'))),
        );
        Navigator.pop(context);
        return;
      }
      _current = TrainingService.instance.toView(it, widget.setup);
    }

    _sessionRemaining = widget.setup.timeLimitSessionSec;
    _taskRemaining = widget.setup.timeLimitTaskSec;

    if (_isMemory) {
      _memoryPhase = true;
      _memoryRemaining = widget.setup.timeLimitTaskSec ?? 0;
      _taskStartAt = null;
      _timer?.cancel();
      _startMemoryTimer();
    } else {
      _taskStartAt = DateTime.now();
      _startTimer();
    }

    if (mounted) setState(() {});
  }

  void _startMemoryTimer() {
    _timer?.cancel();

    if (_memoryRemaining <= 0) {
      _memoryPhase = false;
      _taskStartAt = DateTime.now();
      if (mounted) setState(() {});
      return;
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_ended) return;
      if (_busy) return;
      if (_checked) return;
      if (!_memoryPhase) return;

      _memoryRemaining -= 1;
      if (_memoryRemaining <= 0) {
        _memoryRemaining = 0;
        _memoryPhase = false;
        _timer?.cancel();
        _taskStartAt = DateTime.now();
        if (mounted) setState(() {});
        return;
      }

      if (mounted) setState(() {});
    });
  }

  void _startTimer() {
    _timer?.cancel();
    if (_sessionRemaining == null && _taskRemaining == null) return;

    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (_ended) return;
      if (_busy) return;

      if (_checked) {
        if (mounted) setState(() {});
        return;
      }

      if (_hasTaskTimer) {
        if (_taskRemaining != null) {
          _taskRemaining = _taskRemaining! - 1;
          if (_taskRemaining! <= 0) {
            _taskRemaining = 0;
            await _check(fromTimeout: true);
            return;
          }
        }
      } else if (_hasSessionTimer) {
        if (_sessionRemaining != null) {
          _sessionRemaining = _sessionRemaining! - 1;
          if (_sessionRemaining! <= 0) {
            await _end(status: SessionStatus.timedOut);
            return;
          }
        }
      }

      if (mounted) setState(() {});
    });
  }

  String _fmt(int? sec) {
    if (sec == null) return '';
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _questionText() {
    if (_isMemory && _memoryPhase) return context.t('training.memorize');
    final langLabel = _langLabel(widget.setup.langCode);
    switch (widget.setup.ask) {
      case AskMode.writeOriginal:
        return context.t('training.howWordInLanguage', {'language': langLabel});
      case AskMode.writeTranslationUa:
        return context.t('training.whatTranslation');
      case AskMode.writeReadingUa:
        return context.t('training.whatReading');
    }
  }

  (String main, List<String> details) _memoryCardTexts(TrainingTaskView cur) {
    final it = cur.item;

    String main;
    if (widget.setup.ask == AskMode.writeTranslationUa) {
      main = (it.translationUa ?? '').trim();
    } else if (widget.setup.ask == AskMode.writeReadingUa) {
      main = (it.readingUa ?? '').trim();
    } else {
      if (it.type == ExerciseType.gap) {
        main = TrainingService.instance.extractGapAnswerPublic(it.prompt);
      } else {
        main = it.prompt.trim();
      }
    }
    if (main.isEmpty) main = '—';

    final details = <String>[];

    final showOriginal = widget.setup.showOriginal && widget.setup.ask != AskMode.writeOriginal;
    final showReading = widget.setup.showReadingUa && widget.setup.ask != AskMode.writeReadingUa;
    final showTranslation = widget.setup.showTranslationUa && widget.setup.ask != AskMode.writeTranslationUa;

    if (showOriginal) {
      final orig = it.type == ExerciseType.gap
          ? TrainingService.instance.gapToBlanksPublic(it.prompt)
          : it.prompt.trim();
      if (orig.isNotEmpty) details.add('${TrainingService.instance.langCodePublic(widget.setup.langCode)}: $orig');
    }

    if (showReading) {
      final r = (it.readingUa ?? '').trim();
      if (r.isNotEmpty) details.add(context.t('training.readingValue', {'value': r}));
    }

    if (showTranslation) {
      final t = (it.translationUa ?? '').trim();
      if (t.isNotEmpty) details.add(context.t('training.translationValue', {'value': t}));
    }

    return (main, details);
  }

  Future<void> _check({bool fromTimeout = false}) async {
    if (_busy) return;
    if (_checked) return;
    final cur = _current;
    if (cur == null) return;

    setState(() {
      _busy = true;
      _wasCorrect = false;
      _hasSoftMismatch = false;
      _expectedShown = '';
      _mistakes = 0;
      _lastDelta = 0;
      _normUser = '';
      _normExpected = '';
    });

    final started = _taskStartAt ?? DateTime.now();
    final spentMs = DateTime.now().difference(started).inMilliseconds;

    final user = _inputCtrl.text;

    final res = await TrainingService.instance.checkAnswer(
      userInput: user,
      view: cur,
      ask: widget.setup.ask,
      appSettings: _appSettings,
    );

    await TrainingService.instance.saveTaskResult(
      sessionId: widget.sessionId,
      item: cur.item,
      shownText: cur.shownText,
      expectedAnswer: res.expectedShown,
      userAnswer: user,
      mistakes: res.mistakes,
      scoreDelta: res.scoreDelta,
      timeSpentMs: spentMs,
      isCorrect: res.isCorrect,
    );

    _score += res.scoreDelta;

    if (!fromTimeout) {
      if (res.isCorrect) {
        HapticFeedback.lightImpact();
      } else {
        HapticFeedback.mediumImpact();
      }
    }

    setState(() {
      _wasCorrect = res.isCorrect;
      _hasSoftMismatch = res.hasSoftMismatch;
      _expectedShown = res.expectedShown;
      _mistakes = res.mistakes;
      _lastDelta = res.scoreDelta;
      _normUser = res.normUser;
      _normExpected = res.normExpected;
      _checked = true;
      _busy = false;
    });
  }

  Future<void> _next() async {
    if (_ended) return;

    setState(() {
      _checked = false;
      _wasCorrect = false;
      _hasSoftMismatch = false;
      _expectedShown = '';
      _mistakes = 0;
      _lastDelta = 0;
      _normUser = '';
      _normExpected = '';
    });

    _inputCtrl.clear();

    if (_isFinite) {
      _index++;
      if (_index >= _finite.length) {
        await _end(status: SessionStatus.completed);
        return;
      }
      _current = _finite[_index];
    } else {
      final it = await TrainingService.instance.pickNextRandomUnique(sessionId: widget.sessionId, setup: widget.setup);
      if (it == null) {
        await _end(status: SessionStatus.completed);
        return;
      }
      _index++;
      _current = TrainingService.instance.toView(it, widget.setup);
    }

    _taskRemaining = widget.setup.timeLimitTaskSec;

    if (_isMemory) {
      _memoryPhase = true;
      _memoryRemaining = widget.setup.timeLimitTaskSec ?? 0;
      _taskStartAt = null;
      _timer?.cancel();
      _startMemoryTimer();
    } else {
      _taskStartAt = DateTime.now();
      _startTimer();
    }

    if (mounted) setState(() {});
  }

  Future<void> _end({required SessionStatus status}) async {
    if (_ended) return;
    _ended = true;
    _timer?.cancel();

    await TrainingService.instance.finishSession(sessionId: widget.sessionId, scoreTotal: _score, status: status);

    final tasks = await SessionsRepo.instance.listTasks(widget.sessionId);
    if (!mounted) return;

    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => TrainingResultScreen(sessionId: widget.sessionId, tasks: tasks),
    ));
  }

  Widget _chip(BuildContext context, {required IconData icon, required String text}) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        ],
      ),
    );
  }

  List<String> _splitShown(String s) {
    final lines = s.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return lines.isEmpty ? ['—'] : lines;
  }

  @override
  Widget build(BuildContext context) {
    final cur = _current;
    if (cur == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final progress = _isFinite ? '${_index + 1} / ${_finite.length}' : '${_index + 1}';
    final cs = Theme.of(context).colorScheme;

    final bg = cs.surface;
    final card = cs.surfaceContainerHighest;

    final topTime = _isMemory
        ? (_memoryPhase ? _fmt(_memoryRemaining) : '')
        : (_hasTaskTimer ? _fmt(_taskRemaining) : _fmt(_sessionRemaining));

    final inputDec = InputDecoration(
      hintText: context.t('training.answerHint'),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: cs.outlineVariant.withOpacity(0.85)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: cs.primary, width: 2),
      ),
      filled: true,
      fillColor: cs.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );

    final shownLines = _splitShown(cur.shownText);
    final memTexts = _isMemory ? _memoryCardTexts(cur) : null;

    final showCard = !_isMemory || _memoryPhase;
    final showHeader = !_isMemory || _memoryPhase;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(progress, style: const TextStyle(fontWeight: FontWeight.w900)),
        centerTitle: false,
        actions: [
          _chip(context, icon: Icons.stars_rounded, text: '$_score'),
          const SizedBox(width: 10),
          if (topTime.isNotEmpty) _chip(context, icon: Icons.timer_rounded, text: topTime),
          const SizedBox(width: 12),
        ],
        bottom: _isFinite
            ? PreferredSize(
                preferredSize: const Size.fromHeight(8),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    tween: Tween<double>(
                      begin: _finite.isEmpty ? 0 : (_index / _finite.length).clamp(0.0, 1.0),
                      end: _finite.isEmpty ? 0 : ((_index + 1) / _finite.length).clamp(0.0, 1.0),
                    ),
                    builder: (_, v, __) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: v,
                          minHeight: 6,
                        ),
                      );
                    },
                  ),
                ),
              )
            : null,
      ),
      body: SafeArea(
  child: Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
    child: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showHeader) ...[
                  Text(
                    _questionText(),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                ],

                if (showCard) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: cs.outlineVariant.withOpacity(0.8)),
                    ),
                    child: _isMemory
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                decoration: BoxDecoration(
                                  color: cs.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: cs.outlineVariant.withOpacity(0.7)),
                                ),
                                child: Text(
                                  memTexts!.$1,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.1),
                                ),
                              ),
                              if (memTexts.$2.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                ...List.generate(memTexts.$2.length, (i) {
                                  final line = memTexts.$2[i];
                                  final isLast = i == memTexts.$2.length - 1;
                                  return Padding(
                                    padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: cs.surface,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: cs.outlineVariant.withOpacity(0.7)),
                                      ),
                                      child: Text(line, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                                    ),
                                  );
                                }),
                              ],
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: List.generate(shownLines.length, (i) {
                              final line = shownLines[i];
                              final isDash = line == '—';
                              final isLast = i == shownLines.length - 1;
                              return Padding(
                                padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: cs.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: cs.outlineVariant.withOpacity(0.7)),
                                  ),
                                  child: Text(
                                    isDash ? '—' : line,
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                                  ),
                                ),
                              );
                            }),
                          ),
                  ),
                  const SizedBox(height: 12),
                ],

                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: _isMemory && _memoryPhase
                      ? Container(
                          key: const ValueKey('mem_wait'),
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                          decoration: BoxDecoration(
                            color: card,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: cs.outlineVariant.withOpacity(0.8)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.visibility_rounded, color: cs.onSurfaceVariant),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  context.t('training.watchAndMemorize'),
                                  style: TextStyle(fontWeight: FontWeight.w800, color: cs.onSurfaceVariant),
                                ),
                              ),
                            ],
                          ),
                        )
                      : (!_checked
                          ? TextField(
                              key: const ValueKey('input'),
                              controller: _inputCtrl,
                              enabled: !_busy,
                              autocorrect: false,
                              enableSuggestions: false,
															spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                              decoration: inputDec,
                              onSubmitted: (_) => _check(),
                            )
                          : Container(
                              key: const ValueKey('mismatch'),
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                              decoration: BoxDecoration(
                                color: card,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: cs.outlineVariant.withOpacity(0.8)),
                              ),
                              child: AnimatedMismatchText(
                                user: _normUser,
                                expected: _normExpected,
                                expectedShown: _expectedShown,
                                wasCorrect: _wasCorrect,
                                hasSoftMismatch: _hasSoftMismatch,
                              ),
                            )),
                ),

                const SizedBox(height: 12),

                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  alignment: Alignment.topCenter,
                  child: _checked
                      ? Column(
                          children: [
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        if (!(_isMemory && _memoryPhase)) ...[
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      if (_checked) {
                        await _next();
                      } else {
                        await _check();
                      }
                    },
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: _busy && !_checked
                    ? SizedBox(
                        key: const ValueKey('spin'),
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: cs.onPrimary),
                      )
                    : Icon(
                        _checked ? Icons.navigate_next_rounded : Icons.check_rounded,
                        key: ValueKey(_checked ? 'next' : 'check'),
                      ),
              ),
              label: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Text(
                  _checked ? context.t('training.next') : (_busy ? context.t('training.checking') : context.t('training.check')),
                  key: ValueKey(_checked ? 'l_next' : _busy ? 'l_busy' : 'l_check'),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ),
          if (widget.setup.type == ExerciseType.word && widget.setup.randomInfinite) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _end(status: SessionStatus.manualEnd),
                icon: const Icon(Icons.stop_rounded),
                label: Text(context.t('training.finish'), style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ],
      ],
    ),
  ),
),
    );
  }
}

enum _CharKind { ok, wrong, missingPunct }

class _AlignedChar {
  final String ch;
  final _CharKind kind;
  _AlignedChar(this.ch, this.kind);
}

class AnimatedMismatchText extends StatefulWidget {
  final String user;
  final String expected;
  final String expectedShown;
  final bool wasCorrect;
  final bool hasSoftMismatch;

  const AnimatedMismatchText({
    super.key,
    required this.user,
    required this.expected,
    required this.expectedShown,
    required this.wasCorrect,
    required this.hasSoftMismatch,
  });

  @override
  State<AnimatedMismatchText> createState() => _AnimatedMismatchTextState();
}

class _AnimatedMismatchTextState extends State<AnimatedMismatchText> with SingleTickerProviderStateMixin {
  late AnimationController _c;

  static const int _perCharDelayMs = 85;
  static const int _colorRampMs = 240;
  static const int _baseMs = 520;

  static const _apostrophes = {"'", "`", "’", "ʼ", "´", "ˈ"};

  bool _isApostrophe(String ch) => _apostrophes.contains(ch);

  bool _isOptionalPunct(String ch) => ch == ',' || ch == '.' || ch == '?' || ch == '!' || ch == '…';

  bool _eq(String a, String b) {
    if (a == b) return true;
    if (_isApostrophe(a) && _isApostrophe(b)) return true;
    return false;
  }

  List<_AlignedChar> _align(String u, String e) {
    final out = <_AlignedChar>[];
    var i = 0;
    var j = 0;

    while (i < u.length || j < e.length) {
      final hasU = i < u.length;
      final hasE = j < e.length;

      final uc = hasU ? u[i] : '';
      final ec = hasE ? e[j] : '';

      if (hasU && hasE && _eq(uc, ec)) {
        out.add(_AlignedChar(uc, _CharKind.ok));
        i++;
        j++;
        continue;
      }

      if (hasE && _isOptionalPunct(ec) && (!hasU || !_eq(uc, ec))) {
        out.add(_AlignedChar(ec, _CharKind.missingPunct));
        j++;
        continue;
      }

      if (hasU && _isOptionalPunct(uc) && (!hasE || !_eq(uc, ec))) {
        out.add(_AlignedChar(uc, _CharKind.ok));
        i++;
        continue;
      }

      if (!hasU && hasE) {
        out.add(_AlignedChar('·', _CharKind.wrong));
        j++;
        continue;
      }

      if (hasU && !hasE) {
        out.add(_AlignedChar(uc, _CharKind.wrong));
        i++;
        continue;
      }

      out.add(_AlignedChar(uc.isEmpty ? '·' : uc, _CharKind.wrong));
      i++;
      j++;
    }

    if (out.isEmpty) out.add(_AlignedChar('—', _CharKind.wrong));
    return out;
  }

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: _baseMs));
    _recalcDurationAndRestart();
  }

  @override
  void didUpdateWidget(covariant AnimatedMismatchText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != widget.user ||
        oldWidget.expected != widget.expected ||
        oldWidget.wasCorrect != widget.wasCorrect ||
        oldWidget.hasSoftMismatch != widget.hasSoftMismatch ||
        oldWidget.expectedShown != widget.expectedShown) {
      _recalcDurationAndRestart();
    }
  }

  void _recalcDurationAndRestart() {
    final aligned = _align(widget.user, widget.expected);
    final total = _baseMs + (aligned.length * _perCharDelayMs) + _colorRampMs;
    _c.duration = Duration(milliseconds: total);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final aligned = _align(widget.user, widget.expected);

    final totalMs =
        _c.duration?.inMilliseconds ?? (_baseMs + (aligned.length * _perCharDelayMs) + _colorRampMs);

    final base = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w900,
      height: 1.15,
      color: cs.onSurface,
    );

    final okColor = Colors.green;
    final badColor = cs.error;
    final warnColor = Colors.amber;

    final spans = <InlineSpan>[];

    for (int idx = 0; idx < aligned.length; idx++) {
      final a = aligned[idx];

      final target = a.kind == _CharKind.missingPunct
          ? warnColor
          : (widget.wasCorrect ? okColor : (a.kind == _CharKind.ok ? okColor : badColor));

      final startMs = idx * _perCharDelayMs;
      final endMs = startMs + _colorRampMs;

      final t0 = (startMs / totalMs).clamp(0.0, 1.0);
      final t1 = (endMs / totalMs).clamp(0.0, 1.0);

      final interval = Interval(t0, t1, curve: Curves.easeOut);

      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) {
              final k = interval.transform(_c.value);
              final color = Color.lerp(cs.onSurfaceVariant.withOpacity(0.35), target, k)!;
              return Text(
                a.ch,
                style: base.copyWith(color: color),
              );
            },
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.t('training.yourAnswer'), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w800, fontSize: 12)),
        const SizedBox(height: 10),
        RichText(text: TextSpan(children: spans)),
        const SizedBox(height: 12),
        Text(
          context.t('training.correctValue', {'value': widget.expectedShown}),
          style: TextStyle(fontWeight: FontWeight.w800, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}