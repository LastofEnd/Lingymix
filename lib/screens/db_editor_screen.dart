import 'package:flutter/material.dart';
import '../i18n/app_i18n.dart';
import '../models/enums.dart';
import '../models/item.dart';
import '../repos/items_repo.dart';
import '../repos/languages_repo.dart';

class DbEditorScreen extends StatefulWidget {
  final String? langCode;
  final ExerciseType? type;

  const DbEditorScreen({super.key, this.langCode, this.type});

  @override
  State<DbEditorScreen> createState() => _DbEditorScreenState();
}

class _DbEditorScreenState extends State<DbEditorScreen> {
  bool _loading = true;
  List<String> _langCodes = [];
  String _langCode = 'en';
  ExerciseType _type = ExerciseType.word;

  List<String> _topics = [];
  String? _topic;

  bool _loadingItems = false;
  List<Item> _itemsInTopic = [];

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    setState(() => _loading = true);

    final enabled = await LanguagesRepo.instance.listEnabled();
    final codes = enabled.map((e) => e.code).toList();

    _langCodes = codes.isNotEmpty ? codes : ['en'];

    final initialLang = widget.langCode?.trim().toLowerCase();
    if (initialLang != null && initialLang.isNotEmpty && _langCodes.contains(initialLang)) {
      _langCode = initialLang;
    } else {
      _langCode = _langCodes.first;
    }

    _type = widget.type ?? ExerciseType.word;

    await _reloadTopics();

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
    await _load();
  }

  Future<void> _load() async {
    final t = _topic;
    if (t == null) {
      setState(() => _itemsInTopic = []);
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

  String _typeLabel(BuildContext context, ExerciseType type) =>
      context.t('exercise.${type.name}');

  Future<void> _delete(Item it) async {
    final id = it.id;
    if (id == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('db.deleteEntryTitle')),
        content: Text('“${it.prompt}”'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('common.delete'))),
        ],
      ),
    );

    if (ok != true) return;
    await ItemsRepo.instance.delete(id);
    await _load();
  }

  Future<void> _edit(Item it) async {
    final id = it.id;
    if (id == null) return;

    final topicCtrl = TextEditingController(text: it.topic);
    final promptCtrl = TextEditingController(text: it.prompt);
    final readingCtrl = TextEditingController(text: it.readingUa ?? '');
    final translationCtrl = TextEditingController(text: it.translationUa ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('db.editEntry')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: topicCtrl, decoration: InputDecoration(labelText: ctx.t('common.topic'))),
              const SizedBox(height: 10),
              TextField(controller: promptCtrl, decoration: InputDecoration(labelText: ctx.t('common.original'))),
              const SizedBox(height: 10),
              TextField(controller: readingCtrl, decoration: InputDecoration(labelText: ctx.t('common.reading'))),
              const SizedBox(height: 10),
              TextField(controller: translationCtrl, decoration: InputDecoration(labelText: ctx.t('common.translationUk'))),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('common.save'))),
        ],
      ),
    );

    if (ok != true) return;

    final topic = topicCtrl.text.trim();
    final prompt = promptCtrl.text.trim();
    final readingUa = readingCtrl.text.trim();
    final translationUa = translationCtrl.text.trim();

    if (topic.isEmpty || prompt.isEmpty) return;

    final updated = Item(
      id: id,
      langCode: it.langCode,
      type: it.type,
      topic: topic,
      prompt: prompt,
      readingUa: readingUa.isEmpty ? null : readingUa,
      translationUa: translationUa.isEmpty ? null : translationUa,
      metaJson: it.metaJson,
    );

    await ItemsRepo.instance.upsert(updated);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(context.t('db.editTitle'))),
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
                        decoration: InputDecoration(labelText: context.t('common.language')),
                        items: _langCodes.map((c) => DropdownMenuItem(value: c, child: Text(c.toUpperCase()))).toList(),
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
                        decoration: InputDecoration(labelText: context.t('common.type')),
                        items: ExerciseType.values.map((t) => DropdownMenuItem(value: t, child: Text(_typeLabel(context, t)))).toList(),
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
                  decoration: InputDecoration(labelText: context.t('common.topic')),
                  items: _topics
                    .map((t) => DropdownMenuItem<String>(
                      value: t,
                      child: Text(
                        t,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                      ),
                    ))
                  .toList(),
                selectedItemBuilder: (context) {
                  return _topics.map((t) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        t,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                      ),
                    );
                  }).toList();
                },
                  onChanged: (v) async {
                    setState(() => _topic = v);
                    await _load();
                  },
                ),
                const SizedBox(height: 12),
                if (_loadingItems) const LinearProgressIndicator(),
                const SizedBox(height: 10),
                if (_topic == null)
                  Text(context.t('db.noTopics'), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w800))
                else
                  Card(
                    child: _itemsInTopic.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(context.t('db.noEntriesInTopic'), style: TextStyle(color: cs.onSurfaceVariant)),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _itemsInTopic.length,
                            itemBuilder: (ctx, i) {
                              final it = _itemsInTopic[i];
                              return ListTile(
                                title: Text(it.prompt, maxLines: 2, overflow: TextOverflow.ellipsis),
                                subtitle: Text(it.topic, maxLines: 1, overflow: TextOverflow.ellipsis),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(onPressed: () => _edit(it), icon: const Icon(Icons.edit), tooltip: context.t('common.edit')),
                                    IconButton(onPressed: () => _delete(it), icon: const Icon(Icons.delete), tooltip: context.t('common.delete')),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
              ],
            ),
    );
  }
}