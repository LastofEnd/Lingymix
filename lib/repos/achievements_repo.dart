import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../data/db.dart';
import '../models/achievement.dart';
import '../models/achievement_def.dart';
import '../models/enums.dart';
import '../models/user_achievement.dart';
import 'languages_repo.dart';

class AchievementsRepo {
  AchievementsRepo._();
  static final AchievementsRepo instance = AchievementsRepo._();


  Future<List<Achievement>> listRecentHistory({int limit = 10}) async {
    final d = await AppDb.instance.db;
    final rows = await d.query('achievements', orderBy: 'achieved_at DESC', limit: limit);
    return rows.map(Achievement.fromDb).toList();
  }

  Future<int> addHistory({
    required String code,
    required String title,
    String? description,
    DateTime? achievedAt,
  }) async {
    final d = await AppDb.instance.db;
    final at = achievedAt ?? DateTime.now();
    return d.insert('achievements', {
      'code': code,
      'title': title,
      'description': description,
      'achieved_at': at.millisecondsSinceEpoch,
    });
  }



  Future<int> createDef({
    required String title,
    String? description,
    String? afterText,
    required int icon,
    required List<AchievementCondition> conditions,
  }) async {
    final d = await AppDb.instance.db;
    final id = await d.insert('achievement_defs', {
      'title': title.trim(),
      'description': description?.trim(),
      'after_text': afterText?.trim(),
      'icon': icon,
      'conditions_json': jsonEncode(conditions.map((c) => c.toJson()).toList()),
    });

    await d.insert(
      'user_achievements',
      {
        'def_id': id,
        'progress_json': jsonEncode({'done': <int>[]}),
        'achieved_at': null,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    return id;
  }

  Future<void> deleteDef(int id) async {
    final d = await AppDb.instance.db;
    await d.delete('achievement_defs', where: 'id=?', whereArgs: [id]);
    await d.delete('user_achievements', where: 'def_id=?', whereArgs: [id]);
  }

  Future<List<AchievementDef>> listDefs() async {
    final d = await AppDb.instance.db;
    final rows = await d.query('achievement_defs', orderBy: 'id DESC');
    return rows.map(AchievementDef.fromDb).toList();
  }

  Future<Map<int, UserAchievement>> loadUserProgress() async {
    final d = await AppDb.instance.db;
    final rows = await d.query('user_achievements');
    final map = <int, UserAchievement>{};
    for (final r in rows) {
      final ua = UserAchievement.fromDb(r);
      map[ua.defId] = ua;
    }
    return map;
  }

  Future<UserAchievement> _ensureUserRow(int defId) async {
    final d = await AppDb.instance.db;
    final rows = await d.query('user_achievements', where: 'def_id=?', whereArgs: [defId], limit: 1);
    if (rows.isNotEmpty) return UserAchievement.fromDb(rows.first);

    await d.insert('user_achievements', {'def_id': defId, 'progress_json': jsonEncode({'done': <int>[]}), 'achieved_at': null});
    final again = await d.query('user_achievements', where: 'def_id=?', whereArgs: [defId], limit: 1);
    return UserAchievement.fromDb(again.first);
  }



  Future<int> applyTaskOutcome({
    required String langCode,
    required ExerciseType type,
    required String topic,
    required int itemId,
    required bool isCorrect,
  }) async {
    final d = await AppDb.instance.db;
    final defs = await listDefs();
    if (defs.isEmpty) return 0;

    int completedNow = 0;

    for (final def in defs) {
      if (def.conditions.isEmpty) continue;

      final ua = await _ensureUserRow(def.id);
      if (ua.achievedAt != null) continue;

      final done = Set<int>.from(ua.doneIndexes);

      for (var i = 0; i < def.conditions.length; i++) {
        if (done.contains(i)) continue;
        final c = def.conditions[i];

        if (c.langCode.toLowerCase() != langCode.toLowerCase()) continue;
        if (c.type != type) continue;

        final needPass = c.onPass;
        if (needPass != isCorrect) continue;

        if (c.itemId != null) {
          if (c.itemId != itemId) continue;
        } else if (c.topic != null) {
          if (c.topic != topic) continue;
        } else {

        }

        done.add(i);
      }

      if (done.length == ua.doneIndexes.length) {

        continue;
      }

      final achieved = done.length >= def.conditions.length;
      final at = achieved ? DateTime.now() : null;

      await d.update(
        'user_achievements',
        {
          'progress_json': jsonEncode({'done': done.toList()}),
          'achieved_at': achieved ? at!.millisecondsSinceEpoch : null,
        },
        where: 'def_id=?',
        whereArgs: [def.id],
      );

      if (achieved) {
        completedNow++;
        await addHistory(
          code: 'def_${def.id}',
          title: def.title,
          description: def.description,
          achievedAt: at,
        );
      }
    }

    return completedNow;
  }



  Future<String> exportAllAsTaggedText() async {
    final d = await AppDb.instance.db;

    final langs = await d.query('languages', orderBy: 'name COLLATE NOCASE ASC');
    final defs = await d.query('achievement_defs', orderBy: 'id ASC');
    final prog = await d.query('user_achievements', orderBy: 'def_id ASC');

    final out = <String>[];

    out.add('#languages#');
    out.add(jsonEncode(langs.map((e) => {'code': e['code'], 'name': e['name'], 'enabled': e['enabled']}).toList()));
    out.add('');

    out.add('#achievement_defs#');
    out.add(jsonEncode(defs.map((e) => {
          'id': e['id'],
          'title': e['title'],
          'description': e['description'],
          'afterText': e['after_text'],
          'icon': e['icon'],
          'conditions': jsonDecode((e['conditions_json'] as String?) ?? '[]'),
        }).toList()));
    out.add('');

    out.add('#user_achievements#');
    out.add(jsonEncode(prog.map((e) => {
          'def_id': e['def_id'],
          'progress': jsonDecode((e['progress_json'] as String?) ?? '{}'),
          'achieved_at': e['achieved_at'],
        }).toList()));
    out.add('');

    return out.join('\n');
  }

  Future<int> importFromTaggedText(String text, {required bool replaceAll}) async {
    final blocks = _parseTaggedBlocks(text);
    if (replaceAll) {
      await _clearAllDefsAndProgress();
    }

    final d = await AppDb.instance.db;


    if (blocks.containsKey('languages')) {
      final decoded = jsonDecode(blocks['languages']!);
      if (decoded is List) {
        for (final o in decoded) {
          if (o is! Map) continue;
          final m = Map<String, dynamic>.from(o);
          final code = (m['code'] as String?)?.trim() ?? '';
          final name = (m['name'] as String?)?.trim() ?? '';
          final enabled = (m['enabled'] as int?) ?? 1;
          if (code.isEmpty) continue;
          await d.insert(
            'languages',
            {'code': code.toLowerCase(), 'name': name.isEmpty ? code.toUpperCase() : name, 'enabled': enabled},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    }


    final defIdMap = <int, int>{};
    if (blocks.containsKey('achievement_defs')) {
      final decoded = jsonDecode(blocks['achievement_defs']!);
      if (decoded is List) {
        for (final o in decoded) {
          if (o is! Map) continue;
          final m = Map<String, dynamic>.from(o);
          final title = (m['title'] as String?)?.trim() ?? '';
          if (title.isEmpty) continue;
          final desc = (m['description'] as String?)?.trim();
          final afterText = (m['afterText'] as String?)?.trim();
          final icon = (m['icon'] as int?) ?? 0;
          final condsRaw = m['conditions'];
          final conds = <AchievementCondition>[];
          if (condsRaw is List) {
            for (final c in condsRaw) {
              if (c is! Map) continue;
              final cm = Map<String, Object?>.from(c);
              final cc = AchievementCondition.fromJson(cm);
              conds.add(cc);
              await LanguagesRepo.instance.ensureExists(codeRaw: cc.langCode);
            }
          }
          final oldId = (m['id'] as int?) ?? 0;
          final newId = await createDef(title: title, description: desc, afterText: afterText, icon: icon, conditions: conds);
          if (oldId > 0) defIdMap[oldId] = newId;
        }
      }
    }


    int restored = 0;
    if (blocks.containsKey('user_achievements')) {
      final decoded = jsonDecode(blocks['user_achievements']!);
      if (decoded is List) {
        for (final o in decoded) {
          if (o is! Map) continue;
          final m = Map<String, dynamic>.from(o);
          final oldDefId = (m['def_id'] as int?) ?? 0;
          final newDefId = defIdMap[oldDefId] ?? oldDefId;
          final progress = m['progress'];
          final achievedAt = (m['achieved_at'] as int?);
          if (newDefId <= 0) continue;

          await d.insert(
            'user_achievements',
            {
              'def_id': newDefId,
              'progress_json': jsonEncode(progress ?? {'done': <int>[]}),
              'achieved_at': achievedAt,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          restored++;
        }
      }
    }

    return restored;
  }

  Future<void> _clearAllDefsAndProgress() async {
    final d = await AppDb.instance.db;
    await d.transaction((tx) async {
      await tx.delete('achievement_defs');
      await tx.delete('user_achievements');
    });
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
        curTag = t.substring(1, t.length - 1).trim().toLowerCase();
        continue;
      }
      if (curTag != null) {
        buf.writeln(line);
      }
    }
    flush();
    return out;
  }
}
