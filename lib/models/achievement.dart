class Achievement {
  final int id;
  final String code;
  final String title;
  final String? description;
  final DateTime achievedAt;

  Achievement({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.achievedAt,
  });

  static Achievement fromDb(Map<String, Object?> m) {
    return Achievement(
      id: (m['id'] as int),
      code: (m['code'] as String),
      title: (m['title'] as String),
      description: (m['description'] as String?),
      achievedAt: DateTime.fromMillisecondsSinceEpoch((m['achieved_at'] as int)),
    );
  }
}
