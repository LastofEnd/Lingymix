import 'package:flutter/material.dart';
import '../i18n/app_i18n.dart';
import '../models/achievement_def.dart';
import '../models/enums.dart';
import '../models/item.dart';
import '../models/language.dart';
import '../repos/achievements_repo.dart';
import '../repos/items_repo.dart';
import '../repos/languages_repo.dart';

class AchievementConstructorScreen extends StatefulWidget {
  const AchievementConstructorScreen({super.key});

  @override
  State<AchievementConstructorScreen> createState() => _AchievementConstructorScreenState();
}

class _AchievementConstructorScreenState extends State<AchievementConstructorScreen> {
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

  String _langCode = 'en';
  ExerciseType _type = ExerciseType.word;

  List<Language> _langs = [];
  List<String> _topics = [];
  String? _topic;

  bool _loading = true;
  bool _loadingItems = false;

  List<Item> _itemsInTopic = [];
  final Set<int> _selectedItemIds = {};

  bool _onPass = true;
  int _iconIndex = 0;

  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _afterCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _afterCtrl.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    setState(() => _loading = true);
    final langs = await LanguagesRepo.instance.listEnabled();
    final langCode = langs.isNotEmpty ? langs.first.code : 'en';
    final topics = await ItemsRepo.instance.listTopics(langCode, _type);
    final topic = topics.isNotEmpty ? topics.first : null;

    _langs = langs;
    _langCode = langCode;
    _topics = topics;
    _topic = topic;
    _selectedItemIds.clear();

    if (topic != null) {
      await _loadItems();
    }

    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _reloadTopics() async {
    final topics = await ItemsRepo.instance.listTopics(_langCode, _type);
    String? topic = _topic;
    if (topic == null || !topics.contains(topic)) {
      topic = topics.isNotEmpty ? topics.first : null;
    }
    _topics = topics;
    _topic = topic;
    _selectedItemIds.clear();
    await _loadItems();
  }

  Future<void> _loadItems() async {
    final t = _topic;
    if (t == null) {
      _itemsInTopic = [];
      return;
    }
    setState(() => _loadingItems = true);
    final items = await ItemsRepo.instance.listBy(_langCode, _type, topic: t);
    if (!mounted) return;
    setState(() {
      _itemsInTopic = items.reversed.toList();
      _loadingItems = false;
    });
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

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;

    final topic = _topic;
    if (topic == null) return;

    final description = _descCtrl.text.trim();
    final afterText = _afterCtrl.text.trim();

    final conds = <AchievementCondition>[];

    if (_selectedItemIds.isNotEmpty) {
      for (final id in _selectedItemIds) {
        conds.add(AchievementCondition(langCode: _langCode, type: _type, topic: null, itemId: id, onPass: _onPass));
      }
    } else {
      conds.add(AchievementCondition(langCode: _langCode, type: _type, topic: topic, itemId: null, onPass: _onPass));
    }

    await AchievementsRepo.instance.createDef(
      title: title,
      description: description.isEmpty ? null : description,
      afterText: afterText.isEmpty ? null : afterText,
      icon: _iconIndex,
      conditions: conds,
    );

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final langItems = _langs.isEmpty
        ? const [DropdownMenuItem(value: 'en', child: Text('EN'))]
        : _langs
            .map(
              (l) => DropdownMenuItem(
                value: l.code,
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    '${context.languageName(l.code, fallback: l.name)} (${l.code.toUpperCase()})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            )
            .toList();

    final typeItems = ExerciseType.values
        .map(
          (t) => DropdownMenuItem(
            value: t,
            child: SizedBox(
              width: double.infinity,
              child: Text(_typeLabel(t), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        )
        .toList();

    final topicItems = _topics
        .map(
          (t) => DropdownMenuItem(
            value: t,
            child: SizedBox(
              width: double.infinity,
              child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(context.t('achievement.constructorTitle'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _langCode,
                        isExpanded: true,
                        selectedItemBuilder: (_) => _langs.isEmpty
                            ? [const Text('EN', maxLines: 1, overflow: TextOverflow.ellipsis)]
                            : _langs
                                .map(
                                  (l) => Text(
                                    '${context.languageName(l.code, fallback: l.name)} (${l.code.toUpperCase()})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                                .toList(),
                        items: langItems,
                        decoration: InputDecoration(labelText: context.t('common.language')),
                        onChanged: (v) async {
                          if (v == null) return;
                          setState(() => _langCode = v);
                          await _reloadTopics();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<ExerciseType>(
                        value: _type,
                        isExpanded: true,
                        selectedItemBuilder: (_) => ExerciseType.values
                            .map((t) => Text(_typeLabel(t), maxLines: 1, overflow: TextOverflow.ellipsis))
                            .toList(),
                        items: typeItems,
                        decoration: InputDecoration(labelText: context.t('common.type')),
                        onChanged: (v) async {
                          if (v == null) return;
                          setState(() => _type = v);
                          await _reloadTopics();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _topic,
                  isExpanded: true,
                  selectedItemBuilder: (_) => _topics.map((t) => Text(t, maxLines: 1, overflow: TextOverflow.ellipsis)).toList(),
                  items: topicItems,
                  decoration: InputDecoration(labelText: context.t('common.topic')),
                  onChanged: (v) async {
                    setState(() => _topic = v);
                    _selectedItemIds.clear();
                    await _loadItems();
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<bool>(
                  value: _onPass,
                  isExpanded: true,
                  selectedItemBuilder: (context) => [
                    Text(context.t('achievement.triggerSuccess'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(context.t('achievement.triggerFailure'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                  items: [
                    DropdownMenuItem(
                      value: true,
                      child: SizedBox(
                        width: double.infinity,
                        child: Text(context.t('achievement.triggerSuccess'), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    DropdownMenuItem(
                      value: false,
                      child: SizedBox(
                        width: double.infinity,
                        child: Text(context.t('achievement.triggerFailure'), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  decoration: InputDecoration(labelText: context.t('achievement.trigger')),
                  onChanged: (v) => setState(() => _onPass = v ?? true),
                ),
                const SizedBox(height: 14),
                Text(context.t('achievement.condition'), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (_loadingItems) const LinearProgressIndicator(),
                if (!_loadingItems && _topic == null)
                  Text(context.t('db.noTopics'), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
                if (!_loadingItems && _topic != null) ...[
                  Text(
                    context.t('achievement.selectWordsOptional'),
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 240,
                    child: Card(
                      child: _itemsInTopic.isEmpty
                          ? Center(child: Text(context.t('db.noEntriesInTopic'), style: TextStyle(color: cs.onSurfaceVariant)))
                          : ListView.builder(
                              itemCount: _itemsInTopic.length,
                              itemBuilder: (ctx, i) {
                                final it = _itemsInTopic[i];
                                final id = it.id ?? 0;
                                final selected = _selectedItemIds.contains(id);
                                return CheckboxListTile(
                                  value: selected,
                                  onChanged: (v) {
                                    if (id == 0) return;
                                    setState(() {
                                      if (v == true) {
                                        _selectedItemIds.add(id);
                                      } else {
                                        _selectedItemIds.remove(id);
                                      }
                                    });
                                  },
                                  title: Text(it.prompt, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  dense: true,
                                );
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.t('achievement.typeLabel', {
                      'type': _selectedItemIds.length <= 1
                          ? context.t('achievement.type.static')
                          : context.t('achievement.type.progress', {'count': _selectedItemIds.length}),
                    }),
                    style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w800),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(controller: _titleCtrl, decoration: InputDecoration(labelText: context.t('achievement.titleField'))),
                const SizedBox(height: 10),
                TextField(
                  controller: _descCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(labelText: context.t('achievement.descriptionBefore')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _afterCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(labelText: context.t('achievement.descriptionAfter')),
                ),
                const SizedBox(height: 16),
                Text(context.t('achievement.icon'), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(_icons.length, (i) {
                    final picked = i == _iconIndex;
                    return InkWell(
                      onTap: () => setState(() => _iconIndex = i),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: picked ? cs.primary : cs.outlineVariant),
                          color: picked ? cs.primaryContainer : cs.surface,
                        ),
                        child: Icon(_icons[i], color: picked ? cs.onPrimaryContainer : cs.onSurfaceVariant),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _topic == null ? null : _save,
                  icon: const Icon(Icons.save),
                  label: Text(context.t('achievement.save')),
                ),
              ],
            ),
    );
  }
}