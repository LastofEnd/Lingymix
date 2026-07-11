import '../data/db.dart';
import '../models/session.dart';
import '../models/enums.dart';

class SessionsRepo {
  SessionsRepo._();
  static final SessionsRepo instance = SessionsRepo._();

  Future<List<Session>> listRecent({int limit = 50}) async {
    final d = await AppDb.instance.db;
    final rows = await d.query(
      'sessions',
      orderBy: 'started_at DESC',
      limit: limit,
    );
    return rows.map(Session.fromDb).toList();
  }

  Future<Session?> getById(int id) async {
    final d = await AppDb.instance.db;
    final rows = await d.query(
      'sessions',
      where: 'id=?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Session.fromDb(rows.first);
  }

  Future<List<SessionTask>> listTasks(int sessionId) async {
    final d = await AppDb.instance.db;
    final rows = await d.query(
      'session_tasks',
      where: 'session_id=?',
      whereArgs: [sessionId],
      orderBy: 'id ASC',
    );
    return rows.map(SessionTask.fromDb).toList();
  }

  Future<Map<int, bool>> lastResultsForTopic({
    required String langCode,
    required ExerciseType type,
    required String topic,
  }) async {
    final d = await AppDb.instance.db;
    final rows = await d.rawQuery(
      '''
SELECT st.item_id as item_id, st.is_correct as is_correct
FROM session_tasks st
JOIN (
  SELECT item_id, MAX(id) as max_id
  FROM session_tasks
  GROUP BY item_id
) t ON st.id = t.max_id
JOIN items i ON i.id = st.item_id
WHERE i.lang=? AND i.type=? AND i.topic=?
''',
      [langCode, type.name, topic],
    );

    final m = <int, bool>{};
    for (final r in rows) {
      final id = (r['item_id'] as int?);
      if (id == null) continue;
      final v = (r['is_correct'] as int?) ?? 0;
      m[id] = v == 1;
    }
    return m;
  }

  Future<void> clearAll() async {
    final d = await AppDb.instance.db;
    await d.delete('session_tasks');
    await d.delete('sessions');
  }
}
