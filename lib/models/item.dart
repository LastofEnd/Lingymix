import 'dart:convert';
import 'enums.dart';

class Item {
  final int? id;
  final String langCode;
  final ExerciseType type;
  final String topic;
  final String prompt;
  final String? readingUa;
  final String? translationUa;
  final String metaJson;

  Item({
    this.id,
    required this.langCode,
    required this.type,
    required this.topic,
    required this.prompt,
    this.readingUa,
    this.translationUa,
    this.metaJson = '{}',
  });

  Map<String, Object?> toDb() {
    return {
      'id': id,
      'lang': langCode,
      'type': type.name,
      'topic': topic,
      'prompt': prompt,
      'reading_ua': readingUa,
      'translation_ua': translationUa,
      'meta_json': metaJson,
    };
  }

  static Item fromDb(Map<String, Object?> m) {
    return Item(
      id: (m['id'] as int),
      langCode: (m['lang'] as String),
      type: ExerciseType.values.byName(m['type'] as String),
      topic: (m['topic'] as String),
      prompt: (m['prompt'] as String),
      readingUa: m['reading_ua'] as String?,
      translationUa: m['translation_ua'] as String?,
      metaJson: (m['meta_json'] as String?) ?? '{}',
    );
  }

  Map<String, dynamic> meta() {
    try {
      return (jsonDecode(metaJson) as Map).cast<String, dynamic>();
    } catch (_) {
      return {};
    }
  }
}
