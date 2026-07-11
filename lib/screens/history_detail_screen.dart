import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../i18n/app_i18n.dart';
import '../models/session.dart';
import '../repos/sessions_repo.dart';

class HistoryDetailScreen extends StatefulWidget {
  final int sessionId;

  const HistoryDetailScreen({super.key, required this.sessionId});

  @override
  State<HistoryDetailScreen> createState() => _HistoryDetailScreenState();
}

class _HistoryDetailScreenState extends State<HistoryDetailScreen> {
  Session? _session;
  List<SessionTask> _tasks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _fmt(DateTime dt) => DateFormat('dd.MM.yyyy HH:mm:ss').format(dt);

  String _fmtMs(int ms) {
    final sec = ms ~/ 1000;
    final minutes = sec ~/ 60;
    final seconds = sec % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic>? _parseSettingsJson(Session session) {
    final dynamic value = session;
    final raw = value.settingsJson;
    if (raw is! String || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  String _modeLabel(BuildContext context, String? mode) {
    if (mode == null || mode.trim().isEmpty) return '—';
    final key = 'training.mode.$mode';
    final translated = context.t(key);
    return translated == key ? mode : translated;
  }

  List<String> _shownParts(BuildContext context, Session session) {
    final map = _parseSettingsJson(session);
    if (map == null) return [];

    final showOriginal = (map['showOriginal'] as bool?) ?? true;
    final showReadingUa = (map['showReadingUa'] as bool?) ?? true;
    final showTranslationUa = (map['showTranslationUa'] as bool?) ?? true;

    final result = <String>[];
    if (showOriginal) result.add(context.t('common.original'));
    if (showReadingUa) result.add(context.t('common.reading'));
    if (showTranslationUa) result.add(context.t('common.translation'));
    return result;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final session = await SessionsRepo.instance.getById(widget.sessionId);
    final tasks = await SessionsRepo.instance.listTasks(widget.sessionId);
    if (!mounted) return;
    setState(() {
      _session = session;
      _tasks = tasks;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final session = _session;
    if (session == null) {
      return Scaffold(body: Center(child: Text(context.t('history.sessionMissing'))));
    }

    final totalMs = _tasks.fold(0, (sum, task) => sum + task.timeSpentMs);
    final totalMistakes = _tasks.fold(0, (sum, task) => sum + task.mistakesCount);
    final shown = _shownParts(context, session);

    return Scaffold(
      appBar: AppBar(title: Text(context.t('history.details'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('history.started', {'time': _fmt(session.startedAt)}),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            if (session.endedAt != null)
              Text(context.t('history.finished', {'time': _fmt(session.endedAt!)})),
            const SizedBox(height: 8),
            Text(
              context.t(
                'history.meta',
                {
                  'language': session.langCode.toUpperCase(),
                  'type': context.t('exercise.${session.type.name}'),
                  'topic': session.topic.isEmpty
                      ? context.t('common.noTopic')
                      : session.topic,
                },
              ),
            ),
            Text(context.t('history.mode', {'mode': _modeLabel(context, session.mode)})),
            Text(
              context.t(
                'history.summary',
                {
                  'score': session.scoreTotal,
                  'mistakes': totalMistakes,
                  'time': _fmtMs(totalMs),
                },
              ),
            ),
            if (shown.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(context.t('history.shown', {'items': shown.join(' • ')})),
            ],
            const SizedBox(height: 8),
            if (session.timeLimitSessionSec != null)
              Text(
                context.t(
                  'history.sessionLimit',
                  {'seconds': session.timeLimitSessionSec},
                ),
              ),
            if (session.timeLimitTaskSec != null)
              Text(
                context.t(
                  'history.taskLimit',
                  {'seconds': session.timeLimitTaskSec},
                ),
              ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: _tasks.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (ctx, index) {
                  final task = _tasks[index];
                  return ListTile(
                    title: Text('${index + 1}. ${task.shownText.isEmpty ? '—' : task.shownText}'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ctx.t('history.answer', {'answer': task.userAnswer})),
                        Text(ctx.t('history.correct', {'answer': task.expectedAnswer})),
                        Text(
                          ctx.t(
                            'history.taskSummary',
                            {
                              'score': task.scoreDelta,
                              'mistakes': task.mistakesCount,
                              'time': _fmtMs(task.timeSpentMs),
                            },
                          ),
                        ),
                      ],
                    ),
                    trailing: Icon(
                      task.isCorrect ? Icons.check_circle : Icons.cancel,
                      color: task.isCorrect ? Colors.green : Colors.red,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
