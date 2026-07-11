import 'dart:convert';

import 'package:flutter/material.dart';

import '../i18n/app_i18n.dart';
import '../models/enums.dart';
import '../models/item.dart';
import '../repos/items_repo.dart';
import '../repos/languages_repo.dart';
import '../repos/sessions_repo.dart';

class TopicWordsScreen extends StatefulWidget {
  final String langCode;
  final ExerciseType type;
  final String topic;

  const TopicWordsScreen({
    super.key,
    required this.langCode,
    required this.type,
    required this.topic,
  });

  @override
  State<TopicWordsScreen> createState() => _TopicWordsScreenState();
}

class _TopicWordsScreenState extends State<TopicWordsScreen> {
  bool _loading = true;
  List<Item> _items = [];
  Map<int, bool> _lastResults = {};
  String _langName = '';

  bool _disabled(Item item) {
    final meta = item.meta();
    return meta['disabled'] == true || meta['disabled']?.toString() == 'true';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final items = await ItemsRepo.instance.listBy(
      widget.langCode,
      widget.type,
      topic: widget.topic,
    );
    final results = await SessionsRepo.instance.lastResultsForTopic(
      langCode: widget.langCode,
      type: widget.type,
      topic: widget.topic,
    );
    final names = await LanguagesRepo.instance.codeToNameMap();
    if (!mounted) return;
    setState(() {
      _langName = names[widget.langCode] ?? widget.langCode.toUpperCase();
      _items = items.reversed.toList();
      _lastResults = results;
      _loading = false;
    });
  }

  Future<void> _toggleDisabled(Item item, bool enabled) async {
    final id = item.id;
    if (id == null) return;

    final disable = !enabled;
    await ItemsRepo.instance.setDisabled(id, disable);

    final meta = item.meta();
    if (disable) {
      meta['disabled'] = true;
    } else {
      meta.remove('disabled');
    }

    final next = Item(
      id: item.id,
      langCode: item.langCode,
      type: item.type,
      topic: item.topic,
      prompt: item.prompt,
      readingUa: item.readingUa,
      translationUa: item.translationUa,
      metaJson: jsonEncode(meta),
    );

    final index = _items.indexWhere((entry) => entry.id == item.id);
    if (!mounted) return;
    setState(() {
      if (index >= 0) _items[index] = next;
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Widget _resultIcon(int itemId) {
    if (!_lastResults.containsKey(itemId)) {
      return const SizedBox(width: 22, height: 22);
    }
    final correct = _lastResults[itemId] == true;
    return Icon(
      correct ? Icons.check_circle : Icons.cancel,
      size: 20,
      color: correct ? Colors.green : Colors.red,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final localizedLanguageName = context.languageName(
      widget.langCode,
      fallback: _langName,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.topic} • $localizedLanguageName',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Text(
                    context.t('topic.empty'),
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (ctx, index) {
                    final item = _items[index];
                    final id = item.id ?? 0;
                    final disabled = _disabled(item);

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: _resultIcon(id),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.prompt,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: disabled
                                          ? cs.onSurfaceVariant
                                          : cs.onSurface,
                                    ),
                                  ),
                                  if ((item.readingUa ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      ctx.t(
                                        'topic.reading',
                                        {'value': item.readingUa},
                                      ),
                                      style: TextStyle(color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                  if ((item.translationUa ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      ctx.t(
                                        'topic.translation',
                                        {'value': item.translationUa},
                                      ),
                                      style: TextStyle(color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              children: [
                                Checkbox(
                                  value: !disabled,
                                  onChanged: (value) =>
                                      _toggleDisabled(item, value ?? true),
                                ),
                                Text(
                                  disabled ? context.t('common.off') : context.t('common.on'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
