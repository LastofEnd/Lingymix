import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import '../i18n/app_i18n.dart';
import '../models/enums.dart';
import '../models/item.dart';
import '../repos/items_repo.dart';
import '../repos/languages_repo.dart';
import '../repos/achievements_repo.dart';

class ImportExportService {
  ImportExportService._();
  static final ImportExportService instance = ImportExportService._();

  Future<String?> exportItemsToFile() async {
    final text = await _exportAllItemsAsTaggedText();
    final bytes = utf8.encode(text);

    final pickedPath = await FilePicker.platform.saveFile(
      dialogTitle: AppI18nController.instance.t('file.saveDatabase'),
      fileName: 'lingymix_export.txt',
      type: FileType.custom,
      allowedExtensions: ['txt', 'json'],
      bytes: bytes,
    );

    if (pickedPath == null) return null;

    var path = pickedPath.trim();
    if (path.isEmpty) return null;

    final lower = path.toLowerCase();
    if (!lower.endsWith('.txt') && !lower.endsWith('.json')) {
      path = '$path.txt';
    }

    return path;
  }

  Future<int> importFromTaggedJsonFile({required bool clearBefore}) async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'json'],
      withData: true,
    );
    if (res == null || res.files.isEmpty) return 0;

    final f = res.files.first;
    String text;

    if (f.bytes != null) {
      text = utf8.decode(f.bytes!);
    } else if (f.path != null) {
      text = await File(f.path!).readAsString(encoding: utf8);
    } else {
      return 0;
    }

    return importItemsFromText(text, clearBefore: clearBefore);
  }

  Future<int> importItemsFromText(String text, {required bool clearBefore}) async {
    final blocks = _parseTaggedBlocks(text);
    final items = <Item>[];

    for (final entry in blocks.entries) {
      final tag = entry.key;
      final jsonText = entry.value;

      final spec = _tagToSpec(tag);
      if (spec == null) continue;

      await LanguagesRepo.instance.ensureExists(codeRaw: spec.langCode);

      final decoded = jsonDecode(jsonText);
      if (decoded is! List) continue;

      for (final obj in decoded) {
        if (obj is! Map) continue;
        final m = Map<String, dynamic>.from(obj);

        final topicRaw = (m['topic'] as String?)?.trim() ?? '';
        final topic = topicRaw.isEmpty ? 'Без теми' : topicRaw;

        if (spec.type == ExerciseType.word) {
          final w = (m['w'] as String?)?.trim() ?? '';
          final r = (m['r'] as String?)?.trim();
          final t = (m['t'] as String?)?.trim();
          if (w.isEmpty) continue;

          items.add(Item(
            id: null,
            langCode: spec.langCode,
            type: ExerciseType.word,
            topic: topic,
            prompt: w,
            readingUa: (r == null || r.isEmpty) ? null : r,
            translationUa: (t == null || t.isEmpty) ? null : t,
            metaJson: jsonEncode(m['meta'] ?? {}),
          ));
        } else if (spec.type == ExerciseType.sentence) {
          final s = (m['s'] as String?)?.trim() ?? '';
          final r = (m['r'] as String?)?.trim();
          final t = (m['t'] as String?)?.trim();
          if (s.isEmpty) continue;

          items.add(Item(
            id: null,
            langCode: spec.langCode,
            type: ExerciseType.sentence,
            topic: topic,
            prompt: s,
            readingUa: (r == null || r.isEmpty) ? null : r,
            translationUa: (t == null || t.isEmpty) ? null : t,
            metaJson: jsonEncode(m['meta'] ?? {}),
          ));
        } else {
          final s = (m['s'] as String?)?.trim() ?? '';
          final t = (m['t'] as String?)?.trim();
          if (s.isEmpty) continue;

          items.add(Item(
            id: null,
            langCode: spec.langCode,
            type: ExerciseType.gap,
            topic: topic,
            prompt: s,
            readingUa: null,
            translationUa: (t == null || t.isEmpty) ? null : t,
            metaJson: jsonEncode(m['meta'] ?? {}),
          ));
        }
      }
    }

    await ItemsRepo.instance.importBatch(items, clearBefore: clearBefore);
    return items.length;
  }

  Future<String> _exportAllItemsAsTaggedText() async {
    final rows = await ItemsRepo.instance.dumpAll();
    final groups = <String, List<Map<String, Object?>>>{};

    for (final r in rows) {
      final lang = (r['lang'] as String).toLowerCase();
      final type = (r['type'] as String).toLowerCase();
      final tag = _tagFor(lang, type);
      groups.putIfAbsent(tag, () => []);
      groups[tag]!.add(r);
    }

    final out = <String>[];
    for (final tag in groups.keys) {
      out.add('#$tag#');
      final arr = groups[tag]!.map((r) => _rowToJson(tag, r)).toList();
      out.add(jsonEncode(arr));
      out.add('');
    }
    return out.join('\n');
  }



  Future<String?> exportAchievementsToFile() async {
    final text = await AchievementsRepo.instance.exportAllAsTaggedText();
    final bytes = utf8.encode(text);

    final pickedPath = await FilePicker.platform.saveFile(
      dialogTitle: AppI18nController.instance.t('file.saveAchievements'),
      fileName: 'lingymix_achievements.txt',
      type: FileType.custom,
      allowedExtensions: ['txt', 'json'],
      bytes: bytes,
    );

    if (pickedPath == null) return null;

    var path = pickedPath.trim();
    if (path.isEmpty) return null;

    final lower = path.toLowerCase();
    if (!lower.endsWith('.txt') && !lower.endsWith('.json')) {
      path = '$path.txt';
    }

    return path;
  }

  Future<int> importAchievementsFromFile({required bool replaceAll}) async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'json'],
      withData: true,
    );
    if (res == null || res.files.isEmpty) return 0;

    final f = res.files.first;
    String text;

    if (f.bytes != null) {
      text = utf8.decode(f.bytes!);
    } else if (f.path != null) {
      text = await File(f.path!).readAsString(encoding: utf8);
    } else {
      return 0;
    }

    return AchievementsRepo.instance.importFromTaggedText(text, replaceAll: replaceAll);
  }



  String _tagFor(String lang, String type) {
    if (type == 'word') return '${lang}_word';
    if (type == 'sentence') return '${lang}_sentence';
    return '${lang}_gap';
  }

  Map<String, dynamic> _rowToJson(String tag, Map<String, Object?> r) {
    final topic = (r['topic'] as String?) ?? 'Без теми';
    final prompt = (r['prompt'] as String?) ?? '';
    final reading = (r['reading_ua'] as String?) ?? '';
    final translation = (r['translation_ua'] as String?) ?? '';
    final meta = r['meta'];

    if (tag.endsWith('_word')) {
      final m = <String, dynamic>{'topic': topic, 'w': prompt};
      if (reading.isNotEmpty) m['r'] = reading;
      if (translation.isNotEmpty) m['t'] = translation;
      if (meta is Map || meta is List) m['meta'] = meta;
      return m;
    }

    final m = <String, dynamic>{'topic': topic, 's': prompt};
    if (reading.isNotEmpty) m['r'] = reading;
    if (translation.isNotEmpty) m['t'] = translation;
    if (meta is Map || meta is List) m['meta'] = meta;
    return m;
  }

  Map<String, String> _parseTaggedBlocks(String text) {
    final lines = text.split('\n');
    final out = <String, String>{};

    String? curTag;
    final buf = StringBuffer();

    void flush() {
      final tag = curTag;
      if (tag == null) return;
      final raw = buf.toString().trim();
      buf.clear();
      if (raw.isEmpty) return;
      out[tag] = raw;
    }

    for (final line in lines) {
      final t = line.trim();
      final isTag = t.startsWith('#') && t.endsWith('#') && t.length >= 3;
      if (isTag) {
        flush();
        curTag = t.substring(1, t.length - 1).trim();
        continue;
      }
      if (curTag != null) {
        buf.writeln(line);
      }
    }
    flush();
    return out;
  }

  _TagSpec? _tagToSpec(String tagRaw) {
    final tag = tagRaw.toLowerCase();
    if (!tag.contains('_')) return null;
    final parts = tag.split('_');
    if (parts.length < 2) return null;

    final langCode = parts[0].trim();
    final typeStr = parts[1].trim();

    if (langCode.isEmpty) return null;

    final type = typeStr == 'word'
        ? ExerciseType.word
        : typeStr == 'sentence'
            ? ExerciseType.sentence
            : typeStr == 'gap'
                ? ExerciseType.gap
                : null;
    if (type == null) return null;

    return _TagSpec(langCode: langCode, type: type);
  }
}

class _TagSpec {
  final String langCode;
  final ExerciseType type;

  _TagSpec({required this.langCode, required this.type});
}
