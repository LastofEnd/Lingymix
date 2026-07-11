import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../i18n/app_i18n.dart';
import '../models/enums.dart';
import '../models/item.dart';
import '../models/language.dart';
import '../repos/items_repo.dart';
import '../repos/languages_repo.dart';
import 'db_editor_screen.dart';

class DbScreen extends StatefulWidget {
  const DbScreen({super.key});

  @override
  State<DbScreen> createState() => _DbScreenState();
}

class _DbScreenState extends State<DbScreen> {
  String _langCode = 'en';
  ExerciseType _type = ExerciseType.word;

  final _topicCtrl = TextEditingController();
  final _promptCtrl = TextEditingController();
  final _readingCtrl = TextEditingController();
  final _translationCtrl = TextEditingController();

  bool _loading = false;
  bool _langsLoading = true;
  String? _status;

  List<Language> _enabledLangs = [];
  Map<String, String> _codeToName = {};

  List<String> _topics = [];
  bool _topicsLoading = false;

  @override
  void initState() {
    super.initState();
    _loadLangs();
  }

  @override
  void dispose() {
    _topicCtrl.dispose();
    _promptCtrl.dispose();
    _readingCtrl.dispose();
    _translationCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLangs() async {
    final enabled = await LanguagesRepo.instance.listEnabled();
    final map = await LanguagesRepo.instance.codeToNameMap();
    setState(() {
      _enabledLangs = enabled.isEmpty ? [Language(code: 'en', name: 'Англійська', enabled: true)] : enabled;
      _codeToName = map;
      if (!_enabledLangs.any((l) => l.code == _langCode)) _langCode = _enabledLangs.first.code;
      _langsLoading = false;
    });
    await _refreshTopics();
  }

  Future<void> _refreshTopics() async {
    setState(() => _topicsLoading = true);
    try {
      final list = await ItemsRepo.instance.listTopics(_langCode, _type);
      setState(() {
        _topics = list;
        _topicsLoading = false;
      });
    } catch (e) {
      setState(() {
        _topics = [];
        _topicsLoading = false;
        _status = context.t('common.error', {'error': e});
      });
    }
  }

  Future<void> _pickTopic() async {
    if (_topicsLoading) return;
    if (_topics.isEmpty) {
      setState(() => _status = context.t('db.noTopicsForSelection'));
      return;
    }

    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final searchCtrl = TextEditingController();
        return StatefulBuilder(
          builder: (ctx, setModal) {
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty ? _topics : _topics.where((t) => t.toLowerCase().contains(q)).toList();

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  16 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: searchCtrl,
                      decoration: InputDecoration(
                        labelText: ctx.t('db.searchTopic'),
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onChanged: (_) => setModal(() {}),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final topic = filtered[i];
                          return ListTile(
                            title: Text(topic, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () => Navigator.pop(ctx, topic),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (selected != null) {
      _topicCtrl.text = selected;
      setState(() => _status = null);
    }
  }

  Future<void> _addItem() async {
    final topic = _topicCtrl.text.trim().isEmpty ? 'Без теми' : _topicCtrl.text.trim();
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) return;

    final reading = _readingCtrl.text.trim();
    final translation = _translationCtrl.text.trim();

    final item = Item(
      langCode: _langCode,
      type: _type,
      topic: topic,
      prompt: prompt,
      readingUa: reading.isEmpty ? null : reading,
      translationUa: translation.isEmpty ? null : translation,
      metaJson: jsonEncode({}),
    );

    setState(() => _loading = true);
    try {
      await ItemsRepo.instance.upsert(item);
      _promptCtrl.clear();
      _readingCtrl.clear();
      _translationCtrl.clear();
      _status = context.t('db.added');
      await _refreshTopics();
    } catch (e) {
      _status = context.t('common.error', {'error': e});
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditor() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DbEditorScreen(langCode: _langCode, type: _type)));
    await _refreshTopics();
  }

  Future<void> _importLegacyText() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['txt'], withData: true);
    if (res == null || res.files.isEmpty) return;
    final bytes = res.files.first.bytes;
    if (bytes == null) return;
    final text = utf8.decode(bytes);
    setState(() => _loading = true);
    try {
      final n = await ItemsRepo.instance.importFromText(text);
      _status = context.t('db.imported', {'count': n});
      await _refreshTopics();
    } catch (e) {
      _status = context.t('common.error', {'error': e});
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final langItems = _enabledLangs.isEmpty
        ? const [DropdownMenuItem(value: 'en', child: Text('EN'))]
        : _enabledLangs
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

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('db.title')),
        actions: [
          IconButton(onPressed: _langsLoading ? null : _openEditor, icon: const Icon(Icons.edit)),
          IconButton(onPressed: _loading ? null : _importLegacyText, icon: const Icon(Icons.upload_file)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _langCode,
                  isExpanded: true,
                  selectedItemBuilder: (_) => _enabledLangs.isEmpty
                      ? [const Text('EN', maxLines: 1, overflow: TextOverflow.ellipsis)]
                      : _enabledLangs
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
                  onChanged: _langsLoading
                      ? null
                      : (v) async {
                          if (v == null) return;
                          setState(() => _langCode = v);
                          await _refreshTopics();
                        },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<ExerciseType>(
                  value: _type,
                  isExpanded: true,
                  selectedItemBuilder: (_) => ExerciseType.values
                      .map((t) => Text(context.t('exercise.${t.name}'), maxLines: 1, overflow: TextOverflow.ellipsis))
                      .toList(),
                  items: ExerciseType.values
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(context.t('exercise.${t.name}'), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      )
                      .toList(),
                  decoration: InputDecoration(labelText: context.t('common.type')),
                  onChanged: (v) async {
                    if (v == null) return;
                    setState(() => _type = v);
                    await _refreshTopics();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _topicCtrl,
                  decoration: InputDecoration(labelText: context.t('common.topic')),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: (_langsLoading || _loading) ? null : _pickTopic,
                icon: const Icon(Icons.list),
                tooltip: context.t('db.pickExistingTopic'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(controller: _promptCtrl, decoration: InputDecoration(labelText: context.t('db.text'))),
          const SizedBox(height: 10),
          if (_type != ExerciseType.gap)
            TextField(controller: _readingCtrl, decoration: InputDecoration(labelText: context.t('common.reading'))),
          if (_type != ExerciseType.gap) const SizedBox(height: 10),
          TextField(controller: _translationCtrl, decoration: InputDecoration(labelText: context.t('db.translationUaShort'))),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loading ? null : _addItem,
            icon: const Icon(Icons.add),
            label: Text(context.t('common.add')),
          ),
          if (_topicsLoading) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 12),
          if (_status != null) Text(_status!, style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 16),
          Text(context.t('db.topicsCount', {'count': _topics.length}), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _topics.map((t) => Chip(label: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis))).toList(),
          ),
        ],
      ),
    );
  }
}