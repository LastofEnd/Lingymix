import 'dart:convert';

class UserAchievement {
  final int defId;
  final Set<int> doneIndexes;
  final DateTime? achievedAt;

  UserAchievement({required this.defId, required this.doneIndexes, required this.achievedAt});

  static UserAchievement fromDb(Map<String, Object?> m) {
    final raw = (m['progress_json'] as String?) ?? '{}';
    Set<int> done = {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final arr = decoded['done'] as List?;
        if (arr != null) {
          done = arr.whereType<int>().toSet();
        }
      }
    } catch (_) {}
    final at = (m['achieved_at'] as int?);
    return UserAchievement(
      defId: (m['def_id'] as int),
      doneIndexes: done,
      achievedAt: at == null ? null : DateTime.fromMillisecondsSinceEpoch(at),
    );
  }

  Map<String, Object?> toDb() => {
        'def_id': defId,
        'progress_json': jsonEncode({'done': doneIndexes.toList()}),
        'achieved_at': achievedAt?.millisecondsSinceEpoch,
      };
}
