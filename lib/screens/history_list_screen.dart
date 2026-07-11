import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../i18n/app_i18n.dart';
import '../models/enums.dart';
import '../models/session.dart';
import '../repos/sessions_repo.dart';
import 'history_detail_screen.dart';

class HistoryListScreen extends StatefulWidget {
  const HistoryListScreen({super.key});

  @override
  State<HistoryListScreen> createState() => _HistoryListScreenState();
}

class _HistoryListScreenState extends State<HistoryListScreen> {
  bool _loading = true;
  List<Session> _sessions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _fmt(DateTime dt) => DateFormat('dd.MM.yyyy HH:mm').format(dt);

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await SessionsRepo.instance.listRecent();
    if (!mounted) return;
    setState(() {
      _sessions = list;
      _loading = false;
    });
  }

  String _statusLabel(BuildContext context, SessionStatus status) {
    switch (status) {
      case SessionStatus.completed:
        return context.t('history.status.completed');
      case SessionStatus.timedOut:
        return context.t('history.status.timeout');
      case SessionStatus.manualEnd:
        return context.t('history.status.stopped');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('history.title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _sessions.isEmpty
              ? Center(child: Text(context.t('history.empty')))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _sessions.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (ctx, index) {
                      final session = _sessions[index];
                      return ListTile(
                        title: Text(
                          '${_fmt(session.startedAt)} • ${_statusLabel(ctx, session.status)}',
                        ),
                        subtitle: Text(
                          ctx.t(
                            'history.listSummary',
                            {
                              'language': session.langCode.toUpperCase(),
                              'type': ctx.t('exercise.${session.type.name}'),
                              'topic': session.topic.isEmpty
                                  ? ctx.t('common.noTopic')
                                  : session.topic,
                              'score': session.scoreTotal,
                            },
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => HistoryDetailScreen(sessionId: session.id!),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
    );
  }
}
