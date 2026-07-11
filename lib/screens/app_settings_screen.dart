import 'package:flutter/material.dart';

import '../i18n/app_i18n.dart';
import '../models/language.dart';
import '../repos/languages_repo.dart';
import '../theme/theme_controller.dart';

class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  bool _loading = true;
  List<Language> _langs = [];

  static const List<Color> _palette = [
    Colors.teal,
    Colors.blue,
    Colors.deepPurple,
    Colors.cyan,
    Colors.green,
    Colors.lime,
    Colors.amber,
    Colors.orange,
    Colors.deepOrange,
    Colors.red,
    Colors.pink,
    Colors.brown,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final all = await LanguagesRepo.instance.listAll();
    if (!mounted) return;
    setState(() {
      _langs = all;
      _loading = false;
    });
  }

  Future<void> _toggle(Language language, bool enabled) async {
    final enabledCount = _langs.where((item) => item.enabled).length;
    if (!enabled && enabledCount <= 1) return;
    await LanguagesRepo.instance.setEnabled(language.code, enabled);
    await _load();
  }

  Future<void> _addLanguage() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(ctx.t('settings.language.addTitle')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(labelText: ctx.t('settings.language.name')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: codeCtrl,
                decoration: InputDecoration(labelText: ctx.t('settings.language.codeExample')),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.t('common.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.t('common.add')),
            ),
          ],
        ),
      );

      if (ok != true) return;
      await LanguagesRepo.instance.addLanguage(
        codeRaw: codeCtrl.text,
        name: nameCtrl.text,
      );
      await _load();
    } finally {
      nameCtrl.dispose();
      codeCtrl.dispose();
    }
  }

  Future<void> _importInterfaceLanguage() async {
    final i18n = context.i18n;
    final result = await i18n.importLanguageJson();
    if (!mounted || result.canceled) return;

    if (result.imported && result.code != null) {
      final language = i18n.languages.firstWhere(
        (item) => item.code == result.code,
        orElse: () => AppLanguage(code: result.code!, name: result.code!.toUpperCase()),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.t('settings.language.imported', {'name': language.name}),
          ),
        ),
      );
      return;
    }

    final key = result.error ?? 'settings.language.importError';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.t(key))),
    );
  }

  String _modeLabel(BuildContext context, ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return context.t('settings.theme.system');
      case ThemeMode.light:
        return context.t('settings.theme.light');
      case ThemeMode.dark:
        return context.t('settings.theme.dark');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final themeCtrl = ThemeScope.of(context);
    final i18n = context.i18n;

    return Scaffold(
      appBar: AppBar(title: Text(context.t('settings.title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                Text(
                  context.t('settings.theme.section'),
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: AnimatedBuilder(
                      animation: themeCtrl,
                      builder: (context, _) {
                        final mode = themeCtrl.mode;
                        final seed = themeCtrl.seedColor;
                        final uiModern = themeCtrl.uiModern;
                        final textScale = themeCtrl.textScale;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RadioListTile<ThemeMode>(
                              value: ThemeMode.system,
                              groupValue: mode,
                              onChanged: (value) =>
                                  themeCtrl.setMode(value ?? ThemeMode.system),
                              title: Text(
                                context.t('settings.theme.system'),
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(context.t('settings.theme.systemSubtitle')),
                              dense: true,
                            ),
                            RadioListTile<ThemeMode>(
                              value: ThemeMode.light,
                              groupValue: mode,
                              onChanged: (value) =>
                                  themeCtrl.setMode(value ?? ThemeMode.light),
                              title: Text(
                                context.t('settings.theme.light'),
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(context.t('settings.theme.lightSubtitle')),
                              dense: true,
                            ),
                            RadioListTile<ThemeMode>(
                              value: ThemeMode.dark,
                              groupValue: mode,
                              onChanged: (value) =>
                                  themeCtrl.setMode(value ?? ThemeMode.dark),
                              title: Text(
                                context.t('settings.theme.dark'),
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(context.t('settings.theme.darkSubtitle')),
                              dense: true,
                            ),
                            const SizedBox(height: 10),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                context.t('settings.trainingStyle'),
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(
                                context.t(
                                  uiModern
                                      ? 'settings.trainingStyle.modern'
                                      : 'settings.trainingStyle.block',
                                ),
                              ),
                              value: uiModern,
                              onChanged: themeCtrl.setUiModern,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.t('settings.textSize'),
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Text('A', style: TextStyle(fontWeight: FontWeight.w900)),
                                Expanded(
                                  child: Slider(
                                    value: textScale,
                                    min: 0.85,
                                    max: 1.35,
                                    divisions: 10,
                                    label: '${(textScale * 100).round()}%',
                                    onChanged: themeCtrl.setTextScale,
                                  ),
                                ),
                                const Text(
                                  'A',
                                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context.t(
                                'settings.textScale',
                                {'percent': (textScale * 100).round()},
                              ),
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              context.t('settings.accentColor'),
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: _palette.map((color) {
                                final selected = color.value == seed.value;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => themeCtrl.setSeedColor(color),
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: color,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: selected
                                            ? cs.onSurface
                                            : cs.outlineVariant.withOpacity(0.8),
                                        width: selected ? 3 : 1.2,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              context.t(
                                'settings.theme.selected',
                                {'mode': _modeLabel(context, mode)},
                              ),
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  context.t('settings.language.interface'),
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          value: i18n.languageCode,
                          decoration: InputDecoration(
                            labelText: context.t('settings.language.interface'),
                            prefixIcon: const Icon(Icons.translate_rounded),
                          ),
                          items: i18n.languages
                              .map(
                                (language) => DropdownMenuItem<String>(
                                  value: language.code,
                                  child: Text(
                                    '${language.name} (${language.code.toUpperCase()})',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) i18n.setLanguageCode(value);
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.t('settings.language.interfaceInfo'),
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _importInterfaceLanguage,
                          icon: const Icon(Icons.file_upload_outlined),
                          label: Text(
                            context.t('settings.language.import'),
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.t('settings.language.jsonHint'),
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  context.t('settings.language.learning'),
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.t('settings.language.learningInfo'),
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                ..._langs.map((language) {
                  final enabledCount = _langs.where((item) => item.enabled).length;
                  final canDisable = enabledCount > 1 || !language.enabled;
                  return SwitchListTile(
                    title: Text(
                      '${context.languageName(language.code, fallback: language.name)} '
                      '(${language.code.toUpperCase()})',
                    ),
                    value: language.enabled,
                    onChanged: canDisable ? (value) => _toggle(language, value) : null,
                  );
                }),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: _addLanguage,
                    icon: const Icon(Icons.add),
                    label: Text(
                      context.t('settings.language.add'),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  context.t('settings.language.minimum'),
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ],
            ),
    );
  }
}
