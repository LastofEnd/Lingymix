import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLanguage {
  final String code;
  final String name;
  final bool builtIn;

  const AppLanguage({
    required this.code,
    required this.name,
    this.builtIn = false,
  });
}

class LanguageImportResult {
  final bool imported;
  final bool canceled;
  final String? code;
  final String? error;

  const LanguageImportResult._({
    required this.imported,
    required this.canceled,
    this.code,
    this.error,
  });

  const LanguageImportResult.imported(String code)
      : this._(imported: true, canceled: false, code: code);

  const LanguageImportResult.canceled()
      : this._(imported: false, canceled: true);

  const LanguageImportResult.failed(String error)
      : this._(imported: false, canceled: false, error: error);
}

class AppI18nController extends ChangeNotifier {
  AppI18nController._();

  static final AppI18nController instance = AppI18nController._();

  static const _languageKey = 'settings_interface_language_v2';
  static const _customCodesKey = 'settings_custom_language_codes_v1';
  static const _customPrefix = 'settings_custom_language_v1_';
  static const defaultLanguageCode = 'en';

  SharedPreferences? _prefs;
  String _languageCode = defaultLanguageCode;
  Map<String, Map<String, String>> _translations = const {};
  List<AppLanguage> _languages = const [];

  String get languageCode => _languageCode;
  String get effectiveLanguageCode =>
      _translations.containsKey(_languageCode) ? _languageCode : defaultLanguageCode;
  List<AppLanguage> get languages => List.unmodifiable(_languages);

  static Future<AppI18nController> load() async {
    final controller = instance;
    controller._prefs = await SharedPreferences.getInstance();
    controller._languageCode =
        controller._prefs?.getString(_languageKey) ?? defaultLanguageCode;
    await controller.reloadTranslations(notify: false);
    return controller;
  }

  Future<void> setLanguageCode(String code) async {
    final normalized = _normalizeCode(code);
    if (!_translations.containsKey(normalized) || normalized == _languageCode) {
      return;
    }
    _languageCode = normalized;
    await _prefs?.setString(_languageKey, normalized);
    notifyListeners();
  }

  Future<void> reloadTranslations({bool notify = true}) async {
    final loaded = <String, Map<String, String>>{};
    final builtInCodes = <String>{};
    final files = <String>{};

    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      files.addAll(
        manifest
            .listAssets()
            .where((path) => path.startsWith('assets/i18n/') && path.endsWith('.json')),
      );
    } catch (_) {
      try {
        final raw = await rootBundle.loadString('AssetManifest.json');
        final manifest = jsonDecode(raw) as Map<String, dynamic>;
        files.addAll(
          manifest.keys.where(
            (path) => path.startsWith('assets/i18n/') && path.endsWith('.json'),
          ),
        );
      } catch (_) {}
    }

    for (final path in files.toList()..sort()) {
      try {
        final code = _normalizeCode(path.split('/').last.replaceAll('.json', ''));
        final raw = await rootBundle.loadString(path);
        final map = _decodeTranslationMap(raw);
        if (code.isEmpty || map.isEmpty) continue;
        loaded[code] = map;
        builtInCodes.add(code);
      } catch (_) {}
    }

    final customCodes = _prefs?.getStringList(_customCodesKey) ?? const <String>[];
    for (final rawCode in customCodes) {
      final code = _normalizeCode(rawCode);
      final raw = _prefs?.getString('$_customPrefix$code');
      if (raw == null) continue;
      try {
        final map = _decodeTranslationMap(raw);
        if (map.isNotEmpty) loaded[code] = {...?loaded[code], ...map};
      } catch (_) {}
    }



    loaded['en'] = {..._fallbackEn, ...?loaded['en']};
    loaded['uk'] = {..._fallbackUk, ...?loaded['uk']};
    builtInCodes.addAll(const ['en', 'uk']);

    _translations = loaded;
    _languages = loaded.entries.map((entry) {
      return AppLanguage(
        code: entry.key,
        name: entry.value['com.lastofend.plannig.name'] ??
            entry.value['language.name'] ??
            entry.key.toUpperCase(),
        builtIn: builtInCodes.contains(entry.key),
      );
    }).toList()
      ..sort((a, b) {
        const order = {'en': 0, 'uk': 1};
        final ai = order[a.code] ?? 2;
        final bi = order[b.code] ?? 2;
        if (ai != bi) return ai.compareTo(bi);
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    if (!_translations.containsKey(_languageCode)) {
      _languageCode = defaultLanguageCode;
      await _prefs?.setString(_languageKey, _languageCode);
    }

    if (notify) notifyListeners();
  }

  Future<LanguageImportResult> importLanguageJson() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) {
        return const LanguageImportResult.canceled();
      }

      final file = picked.files.single;
      final bytes = file.bytes;
      if (bytes == null) {
        return const LanguageImportResult.failed('settings.language.importReadError');
      }

      final raw = utf8.decode(bytes, allowMalformed: false);
      final map = _decodeTranslationMap(raw);
      final fileCode = file.name.replaceFirst(RegExp(r'\.json$', caseSensitive: false), '');
      final code = _normalizeCode(
        map['com.lastofend.plannig.code'] ?? map['language.code'] ?? fileCode,
      );
      final name = map['com.lastofend.plannig.name'] ?? map['language.name'];

      if (code.isEmpty || !RegExp(r'^[a-z]{2,3}([_-][a-z0-9]{2,8})?$').hasMatch(code)) {
        return const LanguageImportResult.failed('settings.language.importInvalidCode');
      }
      if (name == null || name.trim().isEmpty) {
        return const LanguageImportResult.failed('settings.language.importMissingName');
      }
      if (map.length < 3) {
        return const LanguageImportResult.failed('settings.language.importInvalidFormat');
      }

      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await prefs.setString('$_customPrefix$code', jsonEncode(map));
      final codes = prefs.getStringList(_customCodesKey)?.toSet() ?? <String>{};
      codes.add(code);
      await prefs.setStringList(_customCodesKey, codes.toList()..sort());
      await reloadTranslations();
      return LanguageImportResult.imported(code);
    } on FormatException {
      return const LanguageImportResult.failed('settings.language.importInvalidJson');
    } catch (_) {
      return const LanguageImportResult.failed('settings.language.importError');
    }
  }

  String t(String key, [Map<String, Object?> values = const {}]) {
    final selected = _translations[effectiveLanguageCode] ?? const <String, String>{};
    final english = _translations['en'] ?? _fallbackEn;
    final ukrainian = _translations['uk'] ?? _fallbackUk;
    var value = selected[key] ?? english[key] ?? ukrainian[key] ?? key;
    for (final entry in values.entries) {
      value = value.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return value;
  }

  String languageName(String code, {String? fallback}) {
    final normalized = _normalizeCode(code);
    final key = 'language.$normalized';
    final translated = t(key);
    if (translated != key) return translated;
    return fallback?.trim().isNotEmpty == true ? fallback! : code.toUpperCase();
  }

  static String _normalizeCode(String raw) => raw.trim().toLowerCase().replaceAll('-', '_');

  static Map<String, String> _decodeTranslationMap(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return const {};
    final result = <String, String>{};

    void flatten(Map<dynamic, dynamic> source, String prefix) {
      for (final entry in source.entries) {
        final key = prefix.isEmpty ? '${entry.key}' : '$prefix.${entry.key}';
        final value = entry.value;
        if (value is Map) {
          flatten(value, key);
        } else if (value != null) {
          result[key] = '$value';
        }
      }
    }

    flatten(decoded, '');
    return result;
  }

  static const _fallbackEn = <String, String>{
    'app.title': 'LingyMix',
    'com.lastofend.plannig.name': 'English',
    'settings.title': 'Settings',
    'settings.language.interface': 'Application language',
    'settings.language.import': 'Import language JSON',
    'settings.language.importReadError': 'Could not read the selected file.',
    'settings.language.importInvalidCode': 'The language code is invalid.',
    'settings.language.importMissingName': 'The language name is missing.',
    'settings.language.importInvalidFormat': 'The translation file contains too few keys.',
    'settings.language.importInvalidJson': 'The selected file is not valid JSON.',
    'settings.language.importError': 'Could not import the language.',
  };

  static const _fallbackUk = <String, String>{
    'app.title': 'LingyMix',
    'com.lastofend.plannig.name': 'Українська',
    'settings.title': 'Налаштування',
    'settings.language.interface': 'Мова застосунку',
    'settings.language.import': 'Імпортувати JSON мови',
    'settings.language.importReadError': 'Не вдалося прочитати вибраний файл.',
    'settings.language.importInvalidCode': 'Некоректний код мови.',
    'settings.language.importMissingName': 'У файлі не вказано назву мови.',
    'settings.language.importInvalidFormat': 'У файлі перекладу замало ключів.',
    'settings.language.importInvalidJson': 'Вибраний файл не є коректним JSON.',
    'settings.language.importError': 'Не вдалося імпортувати мову.',
  };
}

class AppI18nScope extends InheritedNotifier<AppI18nController> {
  const AppI18nScope({
    super.key,
    required AppI18nController controller,
    required Widget child,
  }) : super(notifier: controller, child: child);

  static AppI18nController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppI18nScope>();
    return scope?.notifier ?? AppI18nController.instance;
  }
}

extension AppI18nContextX on BuildContext {
  AppI18nController get i18n => AppI18nScope.of(this);
  String t(String key, [Map<String, Object?> values = const {}]) =>
      AppI18nScope.of(this).t(key, values);
  String languageName(String code, {String? fallback}) =>
      AppI18nScope.of(this).languageName(code, fallback: fallback);
}
