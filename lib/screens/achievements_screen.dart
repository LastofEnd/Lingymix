import 'package:flutter/material.dart';
import '../i18n/app_i18n.dart';
import '../models/achievement_def.dart';
import '../models/user_achievement.dart';
import '../models/enums.dart';
import '../repos/achievements_repo.dart';
import '../repos/languages_repo.dart';
import '../repos/items_repo.dart';
import 'achievement_constructor_screen.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> with TickerProviderStateMixin {
  bool _loading = true;

  List<AchievementDef> _doneDefs = [];
  List<AchievementDef> _todoDefs = [];

  Map<int, UserAchievement> _progress = {};
  Map<String, String> _langNames = {};
  final Map<int, String> _itemPromptCache = {};

  static const _icons = [
    Icons.emoji_events,
    Icons.star,
    Icons.local_fire_department,
    Icons.bolt,
    Icons.psychology,
    Icons.auto_awesome,
    Icons.school,
    Icons.public,
    Icons.favorite,
    Icons.rocket_launch,
  ];

  IconData _icon(int idx) => _icons[(idx % _icons.length).clamp(0, _icons.length - 1)];

  double _pct(AchievementDef d, UserAchievement? u) {
    if (d.conditions.isEmpty) return 0;
    final done = u?.doneIndexes.length ?? 0;
    return (done / d.conditions.length).clamp(0.0, 1.0);
  }

  String _typeLabel(ExerciseType t) {
    switch (t) {
      case ExerciseType.word:
        return context.t('exercise.word');
      case ExerciseType.sentence:
        return context.t('exercise.sentence');
      case ExerciseType.gap:
        return context.t('exercise.gap');
    }
  }

  String _langLabel(String code) {
    final c = code.trim().toLowerCase();
    return context.languageName(c, fallback: _langNames[c]);
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final defs = await AchievementsRepo.instance.listDefs();
    final prog = await AchievementsRepo.instance.loadUserProgress();
    final langNames = await LanguagesRepo.instance.codeToNameMap();

    final done = <AchievementDef>[];
    final todo = <AchievementDef>[];

    for (final d in defs) {
      final u = prog[d.id];
      final isDone = u?.achievedAt != null;
      if (isDone) {
        done.add(d);
      } else {
        todo.add(d);
      }
    }

    int byTitle(AchievementDef a, AchievementDef b) {
      final at = a.title.trim().toLowerCase();
      final bt = b.title.trim().toLowerCase();
      return at.compareTo(bt);
    }

    done.sort(byTitle);
    todo.sort(byTitle);

    if (!mounted) return;
    setState(() {
      _doneDefs = done;
      _todoDefs = todo;
      _progress = prog;
      _langNames = langNames;
      _loading = false;
    });
  }

  Future<void> _openConstructor() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AchievementConstructorScreen()));
    await _load();
  }

  Future<void> _addLanguage() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.t('settings.language.addTitle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: dialogContext.t('settings.language.name'))),
            const SizedBox(height: 10),
            TextField(controller: codeCtrl, decoration: InputDecoration(labelText: dialogContext.t('settings.language.codeExample'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(dialogContext.t('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(dialogContext.t('common.add'))),
        ],
      ),
    );

    if (ok != true) return;

    await LanguagesRepo.instance.addLanguage(codeRaw: codeCtrl.text, name: nameCtrl.text);
    await _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _openDetails(AchievementDef d, UserAchievement? u) async {
    final ids = <int>{};
    for (final c in d.conditions) {
      final id = c.itemId;
      if (id != null && id > 0 && !_itemPromptCache.containsKey(id)) ids.add(id);
    }

    if (ids.isNotEmpty) {
      for (final id in ids) {
        final it = await ItemsRepo.instance.getById(id);
        final prompt = it?.prompt.trim();
        _itemPromptCache[id] = (prompt != null && prompt.isNotEmpty) ? prompt : '#$id';
      }
    }

    if (!mounted) return;

    final done = u?.achievedAt != null;
    final pct = _pct(d, u);

    final rawTitle = d.title.trim();
    final title = rawTitle.isEmpty ? context.t('achievement.unnamed', {'id': d.id}) : rawTitle;

    final desc = done
        ? ((d.afterText?.trim().isNotEmpty == true) ? d.afterText!.trim() : (d.description ?? '').trim())
        : (d.description ?? '').trim();

    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetCtx) {
        final inset = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + inset),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: done ? Colors.deepPurple.shade50 : Colors.grey.shade100,
                          border: Border.all(color: Colors.black12),
                        ),
                        child: Icon(_icon(d.icon), color: Colors.black87),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                            const SizedBox(height: 4),
                            Text(
                              done ? context.t('achievement.completed') : context.t('achievement.notCompletedPercent', {'percent': (pct * 100).round()}),
                              style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (desc.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(desc, style: const TextStyle(color: Colors.black87)),
                  ],
                  if (!done && d.conditions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(value: pct, minHeight: 6),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(context.t('achievement.conditions'), style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  if (d.conditions.isEmpty)
                    Text(context.t('achievement.noConditions'), style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w700))
                  else
                    ...List.generate(d.conditions.length, (i) {
                      final c = d.conditions[i];
                      final doneIdx = u?.doneIndexes.contains(i) == true;

                      final itemPrompt = c.itemId == null ? null : _itemPromptCache[c.itemId!];
                      final where = itemPrompt != null
                          ? context.t('achievement.word', {'word': itemPrompt})
                          : (c.topic != null ? context.t('achievement.topic', {'topic': c.topic}) : context.t('achievement.anyTopic'));

                      final line =
                          '${_langLabel(c.langCode)} • ${_typeLabel(c.type)} • $where • ${c.onPass ? context.t('achievement.successUpper') : context.t('achievement.failureUpper')}';

                      return Container(
                        margin: EdgeInsets.only(bottom: i == d.conditions.length - 1 ? 0 : 8),
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: Colors.white,
                          border: Border.all(color: Colors.black12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              done || doneIdx ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                              color: done || doneIdx ? Colors.deepPurple : Colors.black38,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                line,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: done || doneIdx ? Colors.black87 : Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: sheetCtx,
                              builder: (dialogCtx) => AlertDialog(
                                title: Text(dialogCtx.t('achievement.deleteTitle')),
                                content: Text(dialogCtx.t('achievement.deleteWarning')),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(dialogCtx).pop(false),
                                    child: Text(dialogCtx.t('common.cancel'))),
                                  FilledButton(
                                    onPressed: () => Navigator.of(dialogCtx).pop(true),
                                    child: Text(dialogCtx.t('common.delete'))),
                                ],
                              ),
                            );

                            if (ok != true) return;

                            await AchievementsRepo.instance.deleteDef(d.id);

                            if (Navigator.of(sheetCtx).canPop()) Navigator.of(sheetCtx).pop();
                            if (!mounted) return;
                            await _load();
                          },
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: Text(sheetCtx.t('common.delete'), style: const TextStyle(fontWeight: FontWeight.w900)),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                          child: Text(sheetCtx.t('common.close'), style: const TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tile(AchievementDef d, UserAchievement? u, int index, int total) {
    final done = u?.achievedAt != null;
    final pct = _pct(d, u);

    final rawTitle = d.title.trim();
    final title = rawTitle.isEmpty ? context.t('achievement.unnamed', {'id': d.id}) : rawTitle;

    final desc = done
        ? ((d.afterText?.trim().isNotEmpty == true) ? d.afterText!.trim() : (d.description ?? '').trim())
        : (d.description ?? '').trim();

    final meta = d.conditions.isEmpty ? '' : context.t('achievement.conditionsShort', {'count': d.conditions.length, 'percent': (pct * 100).round()});

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('ach_${d.id}_$index'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openDetails(d, u),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.black12),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(_icon(d.icon), size: 30, color: done ? Colors.deepPurple : Colors.black54),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (done)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: Colors.deepPurple.shade50,
                              border: Border.all(color: Colors.black12),
                            ),
                            child: Text(context.t('common.done'), style: const TextStyle(fontWeight: FontWeight.w900)),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: Colors.grey.shade100,
                              border: Border.all(color: Colors.black12),
                            ),
                            child: Text('${(pct * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w900)),
                          ),
                      ],
                    ),
                    if (desc.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        desc,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                      ),
                    ],
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(meta, style: const TextStyle(color: Colors.black45, fontWeight: FontWeight.w800)),
                    ],
                    if (!done && d.conditions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(value: pct, minHeight: 6),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<AchievementDef> defs, {required bool done}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: done ? Colors.deepPurple.shade50 : Colors.grey.shade100,
                border: Border.all(color: Colors.black12),
              ),
              child: Text('${defs.length}', style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (defs.isEmpty)
          Text(context.t('common.empty'), style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w800))
        else
          ...List.generate(defs.length, (i) {
            final d = defs[i];
            final u = _progress[d.id];
            return Padding(
              padding: EdgeInsets.only(bottom: i == defs.length - 1 ? 0 : 10),
              child: _tile(d, u, i, defs.length),
            );
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('nav.achievements')),
        actions: [
          IconButton(
            tooltip: context.t('achievement.create'),
            onPressed: _openConstructor,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _section(context.t('achievement.notCompleted'), _todoDefs, done: false),
                  const SizedBox(height: 18),
                  _section(context.t('achievement.completed'), _doneDefs, done: true),
                ],
              ),
            ),
    );
  }
}