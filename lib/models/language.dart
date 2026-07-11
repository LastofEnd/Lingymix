class Language {
  final String code;
  final String name;
  final bool enabled;

  Language({required this.code, required this.name, required this.enabled});

  static Language fromDb(Map<String, Object?> m) {
    return Language(
      code: (m['code'] as String),
      name: (m['name'] as String?) ?? (m['code'] as String).toUpperCase(),
      enabled: ((m['enabled'] as int?) ?? 1) == 1,
    );
  }

  Map<String, Object?> toDb() => {
        'code': code,
        'name': name,
        'enabled': enabled ? 1 : 0,
      };
}
