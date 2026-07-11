import 'dart:convert';
import 'package:flutter/material.dart';
import '../i18n/app_i18n.dart';
import '../models/enums.dart';
import '../models/language.dart';
import '../repos/items_repo.dart';
import '../repos/settings_repo.dart';
import '../repos/languages_repo.dart';
import '../services/training_service.dart';
import '../theme/theme_controller.dart';
import 'training_run_screen.dart';
import 'topic_words_screen.dart';

class TrainingSetupScreen extends StatefulWidget {
  const TrainingSetupScreen({super.key});

  @override
  State<TrainingSetupScreen> createState() => _TrainingSetupScreenState();
}

class _TrainingSetupScreenState extends State<TrainingSetupScreen> {
  static const String _kLastSetupKey = 'training_last_setup_json';

  ExerciseType _type = ExerciseType.word;
  String _langCode = 'en';
  List<Language> _enabledLangs = [];

  bool _randomInfinite = false;
  TrainingMode _mode = TrainingMode.normal;

  String? _topic;
  List<String> _topics = [];
  bool _loadingTopics = false;

  final _countCtrl = TextEditingController(text: '20');
  final _timeSessionCtrl = TextEditingController();
  final _timeTaskCtrl = TextEditingController();

  bool _showOriginal = true;
  bool _showReading = true;
  bool _showTranslation = true;

  AskMode _ask = AskMode.writeOriginal;

  bool get _isMemory => _mode == TrainingMode.memory;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _reloadEnabledLanguages();
    await _tryLoadLastSetup();
    if (_type != ExerciseType.word) _randomInfinite = false;
    await _reloadTopics(keepSelectedIfPossible: true);
    if (mounted) setState(() {});
  }

  Future<void> _reloadEnabledLanguages() async {
    final langs = await LanguagesRepo.instance.listEnabled();
    if (langs.isEmpty) {
      final all = await LanguagesRepo.instance.listAll();
      if (all.isNotEmpty) {
        await LanguagesRepo.instance.setEnabled(all.first.code, true);
      }
    }
    final again = await LanguagesRepo.instance.listEnabled();
    _enabledLangs = again;
    if (_enabledLangs.isNotEmpty && !_enabledLangs.any((l) => l.code == _langCode)) {
      _langCode = _enabledLangs.first.code;
    }
  }

  @override
  void dispose() {
    _countCtrl.dispose();
    _timeSessionCtrl.dispose();
    _timeTaskCtrl.dispose();
    super.dispose();
  }

  String _typeLabel(ExerciseType t) {
    switch (t) {
      case ExerciseType.word:
        return context.t('exercise.word');
      case ExerciseType.sentence:
        return context.t('exercise.sentence');
      case ExerciseType.gap:
        return context.t('exercise.gapSingle');
    }
  }

  String _askLabel(AskMode m) {
    switch (m) {
      case AskMode.writeOriginal:
        return context.t('training.askOriginal');
      case AskMode.writeTranslationUa:
        return context.t('training.askTranslation');
      case AskMode.writeReadingUa:
        return context.t('training.askReading');
    }
  }

  int? _parseInt(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    return int.tryParse(t);
  }

  bool get _hasAnyShown => _showOriginal || _showReading || _showTranslation;

  void _toggleShown(String key, bool v) {
    bool nextOriginal = _showOriginal;
    bool nextReading = _showReading;
    bool nextTranslation = _showTranslation;

    if (key == 'original') nextOriginal = v;
    if (key == 'reading') nextReading = v;
    if (key == 'translation') nextTranslation = v;

    final any = nextOriginal || nextReading || nextTranslation;
    if (!any) return;

    setState(() {
      _showOriginal = nextOriginal;
      _showReading = nextReading;
      _showTranslation = nextTranslation;
    });
  }

  bool _canUncheck(bool currentValue) {
    if (!currentValue) return true;
    final cnt = (_showOriginal ? 1 : 0) + (_showReading ? 1 : 0) + (_showTranslation ? 1 : 0);
    return cnt > 1;
  }

  String _shownSummary() {
    final parts = <String>[];
    if (_showOriginal) parts.add(context.t('training.shown.original'));
    if (_showReading) parts.add(context.t('training.shown.reading'));
    if (_showTranslation) parts.add(context.t('training.shown.translation'));
    return parts.join(' • ');
  }

  Future<void> _tryLoadLastSetup() async {
    final raw = await SettingsRepo.instance.getString(_kLastSetupKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return;

      final type = ExerciseType.values.byName((m['type'] as String?) ?? ExerciseType.word.name);
      final lang = (m['lang'] as String?)?.trim().toLowerCase();
      final mode = TrainingMode.values.byName((m['mode'] as String?) ?? TrainingMode.normal.name);

      _type = type;
      if (lang != null && lang.isNotEmpty) _langCode = lang;
      _mode = mode;

      _randomInfinite = (m['randomInfinite'] as bool?) ?? false;
      _topic = (m['topic'] as String?);

      _countCtrl.text = ((m['tasksCount'] as int?) ?? 20).toString();
      final sess = (m['timeLimitSessionSec'] as int?);
      final task = (m['timeLimitTaskSec'] as int?);
      _timeSessionCtrl.text = sess == null ? '' : sess.toString();
      _timeTaskCtrl.text = task == null ? '' : task.toString();

      _showOriginal = (m['showOriginal'] as bool?) ?? true;
      _showReading = (m['showReadingUa'] as bool?) ?? true;
      _showTranslation = (m['showTranslationUa'] as bool?) ?? true;

      _ask = AskMode.values.byName((m['ask'] as String?) ?? AskMode.writeOriginal.name);
    } catch (_) {}
  }

  Future<void> _saveLastSetup() async {
    final m = <String, Object?>{
      'type': _type.name,
      'lang': _langCode,
      'mode': _mode.name,
      'randomInfinite': _randomInfinite,
      'topic': _topic,
      'tasksCount': _randomInfinite ? null : (_parseInt(_countCtrl.text) ?? 20),
      'timeLimitSessionSec': _parseInt(_timeSessionCtrl.text),
      'timeLimitTaskSec': _parseInt(_timeTaskCtrl.text),
      'showOriginal': _showOriginal,
      'showReadingUa': _showReading,
      'showTranslationUa': _showTranslation,
      'ask': _ask.name,
    };
    await SettingsRepo.instance.setString(_kLastSetupKey, jsonEncode(m));
  }

  Future<void> _reloadTopics({required bool keepSelectedIfPossible}) async {
    setState(() => _loadingTopics = true);
    final topics = await ItemsRepo.instance.listTopics(_langCode, _type);
    if (!mounted) return;

    final next = topics;
    String? selected = _topic;
    if (!keepSelectedIfPossible || selected == null || !next.contains(selected)) {
      selected = next.isNotEmpty ? next.first : null;
    }

    setState(() {
      _topics = next;
      _topic = selected;
      _loadingTopics = false;
    });
  }

  Future<void> _openTopicWords() async {
    final t = _topic;
    if (t == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TopicWordsScreen(langCode: _langCode, type: _type, topic: t),
      ),
    );
    await _reloadTopics(keepSelectedIfPossible: true);
  }

  Future<void> _start() async {
    if (!_hasAnyShown) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('training.error.showOne'))),
      );
      return;
    }

    final t = _topic;
    if (t == null && !(_type == ExerciseType.word && _randomInfinite)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('training.error.selectTopic'))),
      );
      return;
    }

    if (_type != ExerciseType.word && _randomInfinite) {
      setState(() => _randomInfinite = false);
    }

    final count = _parseInt(_countCtrl.text) ?? 20;
    final timeSession = _parseInt(_timeSessionCtrl.text);
    final timeTask = _parseInt(_timeTaskCtrl.text);

    if (_isMemory) {
      if (timeTask == null || timeTask <= 0) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('training.error.memoryNeedsTaskLimit'))),
        );
        return;
      }
      if (timeSession != null) _timeSessionCtrl.clear();
    } else {
      if (timeTask != null && timeSession != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('training.error.oneTimerOnly'))),
        );
        return;
      }
    }

    final isInfinite = _type == ExerciseType.word && _randomInfinite;
    final tasksCount = isInfinite ? null : count;
    if (!isInfinite && (tasksCount == null || tasksCount <= 0)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('training.error.questionCount'))),
      );
      return;
    }

    final setup = TrainingSetup(
      type: _type,
      langCode: _langCode,
      topic: isInfinite ? (t ?? 'ALL') : (t ?? ''),
      mode: _mode,
      randomInfinite: isInfinite,
      tasksCount: tasksCount,
      showOriginal: _showOriginal,
      showReadingUa: _showReading,
      showTranslationUa: _showTranslation,
      ask: _ask,
      timeLimitSessionSec: _isMemory ? null : timeSession,
      timeLimitTaskSec: timeTask,
    );

    await _saveLastSetup();

    final sessionId = await TrainingService.instance.startSession(setup);

    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingRunScreen(sessionId: sessionId, setup: setup)));
  }

  Widget _section({
    required BuildContext context,
    required String title,
    String? subtitle,
    required List<Widget> children,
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
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _miniLabel(BuildContext context, String text) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  InputDecoration _fieldDec({
    required BuildContext context,
    required String hint,
    IconData? icon,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: cs.onSurfaceVariant.withOpacity(0.9), fontWeight: FontWeight.w700),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: cs.outlineVariant.withOpacity(0.75)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: cs.primary, width: 2),
      ),
      filled: true,
      fillColor: cs.surface,
      prefixIcon: icon == null ? null : Icon(icon),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _ddItemText(String s) {
    return Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false);
  }

  Widget _toggleChip(
    BuildContext context, {
    required bool selected,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;

    return FilterChip(
      selected: selected,
      onSelected: (_) => onTap(),
      avatar: Icon(icon, size: 18, color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
          color: selected ? cs.onPrimaryContainer : cs.onSurface,
        ),
      ),
      showCheckmark: false,
      selectedColor: cs.primaryContainer,
      backgroundColor: cs.surface,
      side: BorderSide(
        color: selected ? cs.primary : cs.outlineVariant.withOpacity(0.9),
        width: selected ? 1.6 : 1.0,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      elevation: 0,
    );
  }

  Widget _buildModern(BuildContext context) {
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
                    softWrap: false,
                  ),
                ),
              ),
            )
            .toList();

    return Scaffold(
      appBar: AppBar(title: Text(context.t('training.setupTitle'))),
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
                              softWrap: false,
                            ),
                          )
                          .toList(),
                  items: langItems,
                  decoration: InputDecoration(labelText: context.t('common.language')),
                  onChanged: (v) async {
                    if (v == null) return;
                    setState(() => _langCode = v);
                    await _reloadTopics(keepSelectedIfPossible: false);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<ExerciseType>(
                  value: _type,
                  isExpanded: true,
                  selectedItemBuilder: (_) => ExerciseType.values
                      .map((t) => Text(_typeLabel(t), maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false))
                      .toList(),
                  items: ExerciseType.values
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(_typeLabel(t), maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false),
                          ),
                        ),
                      )
                      .toList(),
                  decoration: InputDecoration(labelText: context.t('common.type')),
                  onChanged: (v) async {
                    if (v == null) return;
                    setState(() {
                      _type = v;
                      if (_type != ExerciseType.word) _randomInfinite = false;
                    });
                    await _reloadTopics(keepSelectedIfPossible: false);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _topic,
                  isExpanded: true,
                  selectedItemBuilder: (_) =>
                      _topics.map((t) => Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false)).toList(),
                  items: _topics
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false),
                          ),
                        ),
                      )
                      .toList(),
                  decoration: InputDecoration(labelText: context.t('common.topic')),
                  onChanged: _loadingTopics ? null : (v) => setState(() => _topic = v),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                onPressed: (_topic == null) ? null : _openTopicWords,
                icon: const Icon(Icons.list_alt),
                tooltip: context.t('training.viewAllWords'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: Text(context.t('training.memoryMode')),
            subtitle: Text(context.t(_isMemory ? 'training.memoryNeedsLimit' : 'training.normalMode')),
            value: _isMemory,
            onChanged: (v) => setState(() {
              _mode = v ? TrainingMode.memory : TrainingMode.normal;
              if (v) _timeSessionCtrl.clear();
            }),
          ),
          if (_type == ExerciseType.word)
            SwitchListTile(
              title: Text(context.t('training.infiniteRandom')),
              subtitle: Text(context.t('training.infiniteRandomSubtitle')),
              value: _randomInfinite,
              onChanged: (v) => setState(() => _randomInfinite = v),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _countCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: context.t('training.questionCount')),
            enabled: !(_type == ExerciseType.word && _randomInfinite),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _timeSessionCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: context.t('training.sessionLimit')),
                  enabled: !_isMemory,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _timeTaskCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: context.t('training.taskLimit')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('training.show'), style: const TextStyle(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: _showOriginal,
                    onChanged: _canUncheck(_showOriginal) ? (v) => _toggleShown('original', v ?? false) : null,
                    title: Text(context.t('common.original')),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  CheckboxListTile(
                    value: _showReading,
                    onChanged: _canUncheck(_showReading) ? (v) => _toggleShown('reading', v ?? false) : null,
                    title: Text(context.t('common.reading')),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  CheckboxListTile(
                    value: _showTranslation,
                    onChanged: _canUncheck(_showTranslation) ? (v) => _toggleShown('translation', v ?? false) : null,
                    title: Text(context.t('common.translationUk')),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 6),
                  Text(context.t('training.selectedShown', {'items': _shownSummary()}), style: TextStyle(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<AskMode>(
            value: _ask,
            isExpanded: true,
            selectedItemBuilder: (_) => AskMode.values
                .map((m) => Text(_askLabel(m), maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false))
                .toList(),
            items: AskMode.values
                .map(
                  (m) => DropdownMenuItem(
                    value: m,
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(_askLabel(m), maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false),
                    ),
                  ),
                )
                .toList(),
            decoration: InputDecoration(labelText: context.t('training.ask')),
            onChanged: (v) => setState(() => _ask = v ?? AskMode.writeOriginal),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: (_loadingTopics && !(_type == ExerciseType.word && _randomInfinite)) ? null : _start,
            icon: const Icon(Icons.play_arrow),
            label: Text(context.t('training.startTraining')),
          ),
          if (_loadingTopics) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }

  Widget _buildBlocky(BuildContext context) {
    final showTopic = !(_type == ExerciseType.word && _randomInfinite);
    final cs = Theme.of(context).colorScheme;

    final langItems = _enabledLangs.isEmpty
        ? const [DropdownMenuItem(value: 'en', child: Text('EN'))]
        : _enabledLangs
            .map(
              (l) => DropdownMenuItem(
                value: l.code,
                child: SizedBox(
                  width: double.infinity,
                  child: _ddItemText('${context.languageName(l.code, fallback: l.name)} (${l.code.toUpperCase()})'),
                ),
              ),
            )
            .toList();

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  [
                    _section(
                      context: context,
                      title: context.t('training.main'),
                      subtitle: context.t('training.mainSubtitle'),
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: cs.outlineVariant.withOpacity(0.7)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(context.t('training.memoryModeQuoted'), style: TextStyle(fontWeight: FontWeight.w900)),
                                    SizedBox(height: 2),
                                    Text(context.t('training.memoryModeDescription'), style: TextStyle(fontSize: 12)),
                                  ],
                                ),
                              ),
                              Switch(
                                value: _isMemory,
                                onChanged: (v) {
                                  setState(() {
                                    _mode = v ? TrainingMode.memory : TrainingMode.normal;
                                    if (v) _timeSessionCtrl.clear();
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _miniLabel(context, context.t('training.exerciseType')),
                        DropdownButtonFormField<ExerciseType>(
                          isExpanded: true,
                          value: _type,
                          decoration: _fieldDec(
                            context: context,
                            hint: context.t('training.exerciseTypes'),
                            icon: Icons.tune,
                          ),
                          selectedItemBuilder: (_) => ExerciseType.values
                              .map((t) => _ddItemText(_typeLabel(t)))
                              .toList(),
                          items: ExerciseType.values
                              .map((t) => DropdownMenuItem(value: t, child: SizedBox(width: double.infinity, child: _ddItemText(_typeLabel(t)))))
                              .toList(),
                          onChanged: (v) async {
                            if (v == null) return;
                            setState(() {
                              _type = v;
                              if (_type != ExerciseType.word) _randomInfinite = false;
                            });
                            await _reloadTopics(keepSelectedIfPossible: false);
                          },
                        ),
                        const SizedBox(height: 12),
                        _miniLabel(context, context.t('common.language')),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _langCode,
                          decoration: _fieldDec(
                            context: context,
                            hint: context.t('common.language'),
                            icon: Icons.translate,
                          ),
                          selectedItemBuilder: (_) => _enabledLangs.isEmpty
                              ? [const Text('EN', maxLines: 1, overflow: TextOverflow.ellipsis)]
                              : _enabledLangs
                                  .map((l) => _ddItemText('${context.languageName(l.code, fallback: l.name)} (${l.code.toUpperCase()})'))
                                  .toList(),
                          items: langItems,
                          onChanged: (v) async {
                            if (v == null) return;
                            setState(() => _langCode = v);
                            await _reloadTopics(keepSelectedIfPossible: false);
                          },
                        ),
                        if (_type == ExerciseType.word) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: cs.outlineVariant.withOpacity(0.7)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(context.t('training.randomEndless'), style: TextStyle(fontWeight: FontWeight.w900)),
                                      SizedBox(height: 2),
                                      Text(context.t('training.randomEndlessDescription'), style: TextStyle(fontSize: 12)),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: _randomInfinite,
                                  onChanged: (v) => setState(() => _randomInfinite = v),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      context: context,
                      title: context.t('training.topicAndCount'),
                      subtitle: _randomInfinite && _type == ExerciseType.word
                          ? context.t('training.randomNoTopic')
                          : context.t('training.selectTopicAndCount'),
                      children: [
                        if (showTopic) ...[
                          _miniLabel(context, context.t('common.topic')),
                          if (_loadingTopics)
                            const LinearProgressIndicator()
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    value: _topic,
                                    decoration: _fieldDec(
                                      context: context,
                                      hint: context.t('training.selectTopic'),
                                      icon: Icons.bookmark_outline,
                                    ),
                                    selectedItemBuilder: (_) => _topics.map((t) => _ddItemText(t)).toList(),
                                    items: _topics
                                        .map((t) => DropdownMenuItem(value: t, child: SizedBox(width: double.infinity, child: _ddItemText(t))))
                                        .toList(),
                                    onChanged: (v) => setState(() => _topic = v),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                IconButton(
                                  onPressed: (_topic == null) ? null : _openTopicWords,
                                  icon: const Icon(Icons.list_alt),
                                ),
                              ],
                            ),
                          const SizedBox(height: 12),
                        ],
                        if (!(_type == ExerciseType.word && _randomInfinite)) ...[
                          _miniLabel(context, context.t('training.taskCount')),
                          TextField(
                            controller: _countCtrl,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDec(
                              context: context,
                              hint: context.t('training.example20'),
                              icon: Icons.format_list_numbered,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      context: context,
                      title: context.t('training.whatToShow'),
                      subtitle: context.t('training.showMinimum'),
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _toggleChip(
                              context,
                              selected: _showOriginal,
                              label: context.t('common.original'),
                              icon: Icons.text_fields,
                              onTap: () {
                                if (_showOriginal && !_canUncheck(_showOriginal)) return;
                                _toggleShown('original', !_showOriginal);
                              },
                            ),
                            _toggleChip(
                              context,
                              selected: _showReading,
                              label: context.t('common.reading'),
                              icon: Icons.record_voice_over,
                              onTap: () {
                                if (_showReading && !_canUncheck(_showReading)) return;
                                _toggleShown('reading', !_showReading);
                              },
                            ),
                            _toggleChip(
                              context,
                              selected: _showTranslation,
                              label: context.t('common.translation'),
                              icon: Icons.g_translate,
                              onTap: () {
                                if (_showTranslation && !_canUncheck(_showTranslation)) return;
                                _toggleShown('translation', !_showTranslation);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.t('training.showing', {'items': _shownSummary()}),
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      context: context,
                      title: context.t('training.whatToAsk'),
                      subtitle: _isMemory
                          ? context.t('training.memoryAskInfo')
                          : context.t('training.answerInputInfo'),
                      children: [
                        _miniLabel(context, context.t('training.questionMode')),
                        DropdownButtonFormField<AskMode>(
                          isExpanded: true,
                          value: _ask,
                          decoration: _fieldDec(
                            context: context,
                            hint: context.t('training.selectMode'),
                            icon: Icons.help_outline,
                          ),
                          selectedItemBuilder: (_) => AskMode.values.map((m) => _ddItemText(_askLabel(m))).toList(),
                          items: AskMode.values
                              .map((m) => DropdownMenuItem(value: m, child: SizedBox(width: double.infinity, child: _ddItemText(_askLabel(m)))))
                              .toList(),
                          onChanged: (v) => setState(() => _ask = v ?? AskMode.writeOriginal),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      context: context,
                      title: context.t('training.timer'),
                      subtitle: _isMemory
                          ? context.t('training.timerMemoryInfo')
                          : context.t('training.timerOneField'),
                      children: [
                        if (!_isMemory) ...[
                          _miniLabel(context, context.t('training.sessionLimit')),
                          TextField(
                            controller: _timeSessionCtrl,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDec(
                              context: context,
                              hint: context.t('training.example120'),
                              icon: Icons.timer_outlined,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        _miniLabel(context, context.t('training.taskLimit')),
                        TextField(
                          controller: _timeTaskCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _fieldDec(
                            context: context,
                            hint: _isMemory ? context.t('training.example5') : context.t('training.example10'),
                            icon: Icons.av_timer,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border(top: BorderSide(color: cs.outlineVariant.withOpacity(0.7))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      showTopic ? (_topic ?? context.t('common.noTopic')) : context.t('common.noTopic'),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_langCode.toUpperCase()} • ${_typeLabel(_type)}',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: (_loadingTopics && showTopic) ? null : _start,
                icon: const Icon(Icons.play_arrow),
                label: Text(context.t('training.start')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeCtrl = ThemeScope.of(context);
    return AnimatedBuilder(
      animation: themeCtrl,
      builder: (context, _) {
        return themeCtrl.uiModern ? _buildModern(context) : _buildBlocky(context);
      },
    );
  }
}