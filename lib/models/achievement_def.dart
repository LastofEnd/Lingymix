import 'dart:convert';
import 'enums.dart';

class AchievementCondition {
  final String langCode;
  final ExerciseType type;
  final String? topic;
  final int? itemId;
  final bool onPass;

  AchievementCondition({
    required this.langCode,
    required this.type,
    required this.topic,
    required this.itemId,
    required this.onPass,
  });

  Map<String, Object?> toJson() => {
        'lang': langCode,
        'type': type.name,
        'topic': topic,
        'itemId': itemId,
        'onPass': onPass,
      };

  static AchievementCondition fromJson(Map<String, Object?> m) {
    return AchievementCondition(
      langCode: (m['lang'] as String?) ?? 'en',
      type: ExerciseType.values.byName((m['type'] as String?) ?? ExerciseType.word.name),
      topic: (m['topic'] as String?),
      itemId: (m['itemId'] as int?),
      onPass: (m['onPass'] as bool?) ?? true,
    );
  }
}

class AchievementDef {
  final int id;
  final String title;
  final String? description;
  final String? afterText;
  final int icon;
  final List<AchievementCondition> conditions;

  AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.afterText,
    required this.icon,
    required this.conditions,
  });

  static AchievementDef fromDb(Map<String, Object?> m) {
    final raw = (m['conditions_json'] as String?) ?? '[]';

    List<AchievementCondition> conds = [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        conds = decoded
            .map((e) => AchievementCondition.fromJson(Map<String, Object?>.from(e as Map)))
            .toList();
      }
    } catch (_) {}

    return AchievementDef(
      id: (m['id'] as int),
      title: (m['title'] as String),
      description: (m['description'] as String?),
      afterText: (m['after_text'] as String?),
      icon: (m['icon'] as int?) ?? 0,
      conditions: conds,
    );
  }

  String conditionsJson() => jsonEncode(conditions.map((c) => c.toJson()).toList());
}