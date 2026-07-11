import 'package:flutter/material.dart';

import '../i18n/app_i18n.dart';
import '../models/session.dart';
import 'history_list_screen.dart';
import 'home_shell.dart';

class TrainingResultScreen extends StatelessWidget {
  final int sessionId;
  final List<SessionTask> tasks;

  const TrainingResultScreen({
    super.key,
    required this.sessionId,
    required this.tasks,
  });

  int get _scoreTotal => tasks.fold(0, (sum, task) => sum + task.scoreDelta);
  int get _mistakesTotal => tasks.fold(0, (sum, task) => sum + task.mistakesCount);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('training.result'))),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('common.score', {'score': _scoreTotal}),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(context.t('common.mistakes', {'count': _mistakesTotal})),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: tasks.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, index) {
                  final task = tasks[index];
                  final correct = task.isCorrect;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(task.shownText),
                            const SizedBox(height: 6),
                            Text(context.t('history.answer', {'answer': task.userAnswer})),
                            Text(context.t('history.correct', {'answer': task.expectedAnswer})),
                            Text(
                              context.t(
                                'training.resultTaskSummary',
                                {
                                  'score': task.scoreDelta,
                                  'mistakes': task.mistakesCount,
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        correct ? Icons.check_circle : Icons.cancel,
                        color: correct ? Colors.green : Colors.red,
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const HomeShell()),
                        (_) => false,
                      );
                    },
                    child: Text(context.t('nav.menu')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const HistoryListScreen()),
                      );
                    },
                    child: Text(context.t('nav.history')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
