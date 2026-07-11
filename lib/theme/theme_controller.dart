import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  static const _kModeKey = 'theme_mode';
  static const _kSeedKey = 'theme_seed';
  static const _kUiStyleKey = 'ui_style';
  static const _kTextScaleKey = 'text_scale';

  ThemeMode _mode;
  Color _seedColor;
  bool _uiModern;
  double _textScale;

  ThemeController._(this._mode, this._seedColor, this._uiModern, this._textScale);

  ThemeMode get mode => _mode;
  Color get seedColor => _seedColor;
  bool get uiModern => _uiModern;
  double get textScale => _textScale;

  static Future<ThemeController> load() async {
    final prefs = await SharedPreferences.getInstance();
    final rawMode = prefs.getString(_kModeKey) ?? 'system';
    final rawSeed = prefs.getInt(_kSeedKey);
    final uiModern = prefs.getBool(_kUiStyleKey) ?? true;
    final textScale = prefs.getDouble(_kTextScaleKey) ?? 1.0;

    final seed = rawSeed == null ? Colors.teal : Color(rawSeed);

    return ThemeController._(_fromRaw(rawMode), seed, uiModern, textScale.clamp(0.7, 1.6));
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kModeKey, _toRaw(mode));
  }

  Future<void> setSeedColor(Color c) async {
    if (_seedColor.value == c.value) return;
    _seedColor = c;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kSeedKey, c.value);
  }

  Future<void> setUiModern(bool v) async {
    if (_uiModern == v) return;
    _uiModern = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kUiStyleKey, v);
  }

  Future<void> setTextScale(double v) async {
    final nv = v.clamp(0.7, 1.6);
    if (_textScale == nv) return;
    _textScale = nv;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kTextScaleKey, nv);
  }

  static ThemeMode _fromRaw(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String _toRaw(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
      default:
        return 'system';
    }
  }
}

class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required Widget child,
  }) : super(notifier: controller, child: child);

  static ThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    if (scope == null || scope.notifier == null) {
      throw FlutterError('ThemeScope not found in widget tree');
    }
    return scope.notifier!;
  }
}