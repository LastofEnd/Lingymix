import 'package:sqflite/sqflite.dart';
import '../data/db.dart';
import '../models/language.dart';

class LanguagesRepo {
  LanguagesRepo._();
  static final LanguagesRepo instance = LanguagesRepo._();

  Future<List<Language>> listAll() async {
    final d = await AppDb.instance.db;
    final rows = await d.query('languages', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(Language.fromDb).toList();
  }

  Future<List<Language>> listEnabled() async {
    final d = await AppDb.instance.db;
    final rows = await d.query('languages', where: 'enabled=1', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(Language.fromDb).toList();
  }

  Future<void> setEnabled(String code, bool enabled) async {
    final d = await AppDb.instance.db;
    await d.update('languages', {'enabled': enabled ? 1 : 0}, where: 'code=?', whereArgs: [code]);
  }

  Future<void> addLanguage({required String codeRaw, required String name}) async {
    final code = codeRaw.trim().toLowerCase();
    if (code.isEmpty) return;
    final d = await AppDb.instance.db;
    await d.insert(
      'languages',
      {'code': code, 'name': name.trim().isEmpty ? code.toUpperCase() : name.trim(), 'enabled': 1},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> ensureExists({required String codeRaw}) async {
    final code = codeRaw.trim().toLowerCase();
    if (code.isEmpty) return;
    final d = await AppDb.instance.db;
    final rows = await d.query('languages', columns: ['code'], where: 'code=?', whereArgs: [code], limit: 1);
    if (rows.isNotEmpty) return;
    await d.insert('languages', {'code': code, 'name': code.toUpperCase(), 'enabled': 1});
  }

  Future<Map<String, String>> codeToNameMap() async {
    final all = await listAll();
    return {for (final l in all) l.code: l.name};
  }
}
