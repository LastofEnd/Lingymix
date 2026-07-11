import 'package:flutter/material.dart';
import '../i18n/app_i18n.dart';
import '../models/session.dart';
import '../models/achievement.dart';
import '../repos/sessions_repo.dart';
import '../repos/achievements_repo.dart';
import 'history_detail_screen.dart';
import 'achievements_screen.dart';

class UserScreen extends StatefulWidget {
  const UserScreen({super.key});

  @override
  State<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen> {
  bool _loading = true;
  List<Session> _sessions = [];
  List<Achievement> _achievements = [];

  String _two(int v) => v < 10 ? '0$v' : '$v';

  String _fmt(DateTime d) {
    return '${_two(d.day)}.${_two(d.month)}.${d.year} ${_two(d.hour)}:${_two(d.minute)}';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final s = await SessionsRepo.instance.listRecent(limit: 3);
    final a = await AchievementsRepo.instance.listRecentHistory(limit: 3);
    if (!mounted) return;
    setState(() {
      _sessions = s;
      _achievements = a;
      _loading = false;
    });
  }

  Widget _section({
    required BuildContext context,
    required String title,
    required Widget child,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            _section(
              context: context,
              title: context.t('user.recentTraining'),
              child: _sessions.isEmpty
                  ? Text(
                      context.t('user.noTraining'),
                      style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700),
                    )
                  : Column(
                      children: List.generate(_sessions.length, (i) {
                        final s = _sessions[i];
                        final isLast = i == _sessions.length - 1;
                        return Padding(
                          padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () async {
                              await Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => HistoryDetailScreen(sessionId: s.id),
                              ));
                            },
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                              decoration: BoxDecoration(
                                color: cs.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: cs.outlineVariant.withOpacity(0.7)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.history_rounded),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.topic.isEmpty ? context.t('common.noTopic') : s.topic,
                                          style: const TextStyle(fontWeight: FontWeight.w900),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${_fmt(s.startedAt)} • ${s.langCode.toUpperCase()} • ${context.t('exercise.${s.type.name}')}',
                                          style: TextStyle(
                                            color: cs.onSurfaceVariant,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: cs.outlineVariant.withOpacity(0.8)),
                                    ),
                                    child: Text(
                                      '${s.scoreTotal}',
                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
            ),
            const SizedBox(height: 14),
            _section(
              context: context,
              title: context.t('user.recentAchievements'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_achievements.isEmpty)
                    Text(
                      context.t('user.noAchievements'),
                      style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700),
                    )
                  else
                    ...List.generate(_achievements.length, (i) {
                      final a = _achievements[i];
                      final isLast = i == _achievements.length - 1;
                      return Padding(
                        padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: cs.outlineVariant.withOpacity(0.7)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.emoji_events_rounded, color: cs.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      a.title,
                                      style: const TextStyle(fontWeight: FontWeight.w900),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _fmt(a.achievedAt),
                                      style: TextStyle(
                                        color: cs.onSurfaceVariant,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AchievementsScreen()));
                      },
                      icon: const Icon(Icons.grid_view_rounded),
                      label: Text(context.t('user.allAchievements'), style: const TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
