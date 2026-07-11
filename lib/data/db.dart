import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final path = p.join(dir, 'trainer_app.db');
    _db = await openDatabase(
      path,
      version: 4,
      onCreate: (d, v) async {
        await d.execute('''
CREATE TABLE items(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  lang TEXT NOT NULL,
  type TEXT NOT NULL,
  topic TEXT NOT NULL,
  prompt TEXT NOT NULL,
  reading_ua TEXT,
  translation_ua TEXT,
  meta_json TEXT NOT NULL
);
''');
        await d.execute('''
CREATE INDEX idx_items_main ON items(lang, type, topic);
''');
        await d.execute('''
CREATE TABLE sessions(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  started_at INTEGER NOT NULL,
  ended_at INTEGER,
  lang TEXT NOT NULL,
  type TEXT NOT NULL,
  topic TEXT NOT NULL,
  mode TEXT,
  score_total INTEGER NOT NULL,
  time_limit_session_sec INTEGER,
  time_limit_task_sec INTEGER,
  status TEXT NOT NULL,
  settings_json TEXT NOT NULL
);
''');
        await d.execute('''
CREATE INDEX idx_sessions_started ON sessions(started_at DESC);
''');
        await d.execute('''
CREATE TABLE session_tasks(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  session_id INTEGER NOT NULL,
  item_id INTEGER NOT NULL,
  shown_text TEXT NOT NULL,
  expected_answer TEXT NOT NULL,
  user_answer TEXT NOT NULL,
  mistakes_count INTEGER NOT NULL,
  score_delta INTEGER NOT NULL,
  time_spent_ms INTEGER NOT NULL,
  is_correct INTEGER NOT NULL
);
''');
        await d.execute('''
CREATE INDEX idx_session_tasks_sid ON session_tasks(session_id);
''');
        await d.execute('''
CREATE TABLE achievements(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  code TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT,
  achieved_at INTEGER NOT NULL
);
''');
        await d.execute('''
CREATE INDEX idx_achievements_time ON achievements(achieved_at DESC);
''');


        await d.execute('''
CREATE TABLE achievement_defs(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  description TEXT,
  after_text TEXT,
  icon INTEGER NOT NULL,
  conditions_json TEXT NOT NULL
);
''');
        await d.execute('''
CREATE TABLE user_achievements(
  def_id INTEGER PRIMARY KEY,
  progress_json TEXT NOT NULL,
  achieved_at INTEGER
);
''');



        await d.execute('''
CREATE TABLE languages(
  code TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  enabled INTEGER NOT NULL
);
''');
        await d.insert('languages', {'code': 'en', 'name': 'Англійська', 'enabled': 1});
        await d.insert('languages', {'code': 'pl', 'name': 'Польська', 'enabled': 1});
        await d.insert('languages', {'code': 'ua', 'name': 'Українська', 'enabled': 1});

        await d.execute('''
CREATE TABLE app_settings(
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
''');
        await d.insert('app_settings', {'key': 'ignore_case', 'value': '1'});
        await d.insert('app_settings', {'key': 'collapse_spaces', 'value': '1'});
        await d.insert('app_settings', {'key': 'show_correct_after_miss', 'value': '1'});
        await d.insert('app_settings', {'key': 'auto_next_on_correct', 'value': '0'});
      },
      onUpgrade: (d, oldV, newV) async {
        if (oldV < 2) {
          await d.transaction((tx) async {
            await tx.execute('''
CREATE TABLE items_new(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  lang TEXT NOT NULL,
  type TEXT NOT NULL,
  topic TEXT NOT NULL,
  prompt TEXT NOT NULL,
  reading_ua TEXT,
  translation_ua TEXT,
  meta_json TEXT NOT NULL
);
''');
            await tx.execute('''
INSERT INTO items_new(id, lang, type, topic, prompt, reading_ua, translation_ua, meta_json)
SELECT id, lang, type, topic, prompt, reading_ua, translation_ua, meta_json
FROM items;
''');
            await tx.execute('DROP TABLE items;');
            await tx.execute('ALTER TABLE items_new RENAME TO items;');
            await tx.execute('DROP INDEX IF EXISTS idx_items_main;');
            await tx.execute('CREATE INDEX idx_items_main ON items(lang, type, topic);');
          });
        }
        if (oldV < 3) {
          await d.execute('''
CREATE TABLE IF NOT EXISTS achievements(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  code TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT,
  achieved_at INTEGER NOT NULL
);
''');
          await d.execute('''
CREATE INDEX IF NOT EXISTS idx_achievements_time ON achievements(achieved_at DESC);
''');
        }

        if (oldV < 4) {
          await d.execute('''
CREATE TABLE IF NOT EXISTS languages(
  code TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  enabled INTEGER NOT NULL
);
''');
          await d.insert('languages', {'code': 'en', 'name': 'Англійська', 'enabled': 1},
              conflictAlgorithm: ConflictAlgorithm.ignore);
          await d.insert('languages', {'code': 'pl', 'name': 'Польська', 'enabled': 1},
              conflictAlgorithm: ConflictAlgorithm.ignore);
          await d.insert('languages', {'code': 'ua', 'name': 'Українська', 'enabled': 1},
              conflictAlgorithm: ConflictAlgorithm.ignore);

          await d.execute('''
CREATE TABLE IF NOT EXISTS achievement_defs(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  description TEXT,
  after_text TEXT,
  icon INTEGER NOT NULL,
  conditions_json TEXT NOT NULL
);
''');
          await d.execute('''
CREATE TABLE IF NOT EXISTS user_achievements(
  def_id INTEGER PRIMARY KEY,
  progress_json TEXT NOT NULL,
  achieved_at INTEGER
);
''');
        }


      },
    );
    return _db!;
  }
}
