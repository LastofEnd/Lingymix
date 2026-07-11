import 'package:sqflite/sqflite.dart';
import '../data/db.dart';

class SettingsRepo {
  SettingsRepo._();
  static final SettingsRepo instance = SettingsRepo._();

  Future<Map<String, bool>> load() async {
    final d = await AppDb.instance.db;
    final rows = await d.query('app_settings');
    final map = <String, bool>{};
    for (final r in rows) {
      final k = r['key'] as String;
      final v = r['value'] as String;
      map[k] = v == '1';
    }
    return map;
  }

  Future<void> setBool(String key, bool value) async {
    final d = await AppDb.instance.db;
    await d.insert(
      'app_settings',
      {'key': key, 'value': value ? '1' : '0'},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getString(String key) async {
    final d = await AppDb.instance.db;
    final rows = await d.query(
      'app_settings',
      columns: ['value'],
      where: 'key=?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setString(String key, String value) async {
    final d = await AppDb.instance.db;
    await d.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> remove(String key) async {
    final d = await AppDb.instance.db;
    await d.delete('app_settings', where: 'key=?', whereArgs: [key]);
  }
}
