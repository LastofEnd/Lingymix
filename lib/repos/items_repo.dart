import 'dart:convert';
import '../data/db.dart';
import '../models/enums.dart';
import '../models/item.dart';
import 'languages_repo.dart';

class ItemsRepo {
  ItemsRepo._();
  static final ItemsRepo instance = ItemsRepo._();

  Future<int> upsert(Item item) async {
    final d = await AppDb.instance.db;
    if (item.id == null) {
      return d.insert('items', item.toDb());
    } else {
      await d.update('items', item.toDb(), where: 'id=?', whereArgs: [item.id]);
      return item.id!;
    }
  }

  Future<void> delete(int id) async {
    final d = await AppDb.instance.db;
    await d.delete('items', where: 'id=?', whereArgs: [id]);
  }

  Future<List<Item>> listBy(String langCode, ExerciseType type, {String? topic}) async {
    final d = await AppDb.instance.db;
    final where = topic == null ? 'lang=? AND type=?' : 'lang=? AND type=? AND topic=?';
    final args = topic == null ? [langCode, type.name] : [langCode, type.name, topic];
    final rows = await d.query('items', where: where, whereArgs: args, orderBy: 'id DESC');
    return rows.map(Item.fromDb).toList();
  }

  Future<List<String>> listTopics(String langCode, ExerciseType type) async {
    final d = await AppDb.instance.db;
    final rows = await d.rawQuery(
      'SELECT DISTINCT topic FROM items WHERE lang=? AND type=? ORDER BY topic COLLATE NOCASE ASC',
      [langCode, type.name],
    );
    return rows.map((e) => e['topic'] as String).toList();
  }

  Future<Item?> getById(int id) async {
    final d = await AppDb.instance.db;
    final rows = await d.query('items', where: 'id=?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return Item.fromDb(rows.first);
  }

  Future<void> setDisabled(int id, bool disabled) async {
    final d = await AppDb.instance.db;
    final rows = await d.query('items', columns: ['meta_json'], where: 'id=?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    Map<String, dynamic> meta;
    try {
      meta = (jsonDecode((rows.first['meta_json'] as String?) ?? '{}') as Map).cast<String, dynamic>();
    } catch (_) {
      meta = {};
    }
    if (disabled) {
      meta['disabled'] = true;
    } else {
      meta.remove('disabled');
    }
    await d.update('items', {'meta_json': jsonEncode(meta)}, where: 'id=?', whereArgs: [id]);
  }

  Future<int> countAll() async {
    final d = await AppDb.instance.db;
    final rows = await d.rawQuery('SELECT COUNT(*) as c FROM items');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<List<Map<String, Object?>>> dumpAll() async {
    final d = await AppDb.instance.db;
    final rows = await d.query('items', orderBy: 'id ASC');
    return rows.map((r) {
      return {
        'lang': r['lang'],
        'type': r['type'],
        'topic': r['topic'],
        'prompt': r['prompt'],
        'reading_ua': r['reading_ua'],
        'translation_ua': r['translation_ua'],
        'meta': jsonDecode((r['meta_json'] as String?) ?? '{}'),
      };
    }).toList();
  }

  Future<void> importBatch(List<Item> items, {bool clearBefore = false}) async {
    final d = await AppDb.instance.db;
    await d.transaction((tx) async {
      if (clearBefore) {
        await tx.delete('items');
      }
      for (final it in items) {
        await tx.insert('items', it.toDb());
      }
    });
  }


  Future<int> importFromText(String text) async {
    final d = await AppDb.instance.db;
    final lines = text.replaceAll('\r\n', '\n').split('\n');

    String? currentLang;
    ExerciseType currentType = ExerciseType.word;

    int inserted = 0;

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('#') && line.endsWith('#')) {
        final tag = line.substring(1, line.length - 1).trim().toLowerCase();
        if (tag.contains('_')) {
          final parts = tag.split('_');
          if (parts.length >= 2) {
            currentLang = parts[0];
            final t = parts[1];
            currentType = t == 'sentence'
                ? ExerciseType.sentence
                : t == 'gap'
                    ? ExerciseType.gap
                    : ExerciseType.word;
          }
        } else {
          currentLang = tag;
          currentType = ExerciseType.word;
        }
        if (currentLang != null) {
          await LanguagesRepo.instance.ensureExists(codeRaw: currentLang!);
        }
        continue;
      }

      if (currentLang == null) continue;

      await d.insert('items', Item(langCode: currentLang!, type: currentType, topic: 'Без теми', prompt: line).toDb());
      inserted++;
    }

    return inserted;
  }
}
