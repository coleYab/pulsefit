import 'package:flutter/material.dart';
import 'package:gym_app/data/app_settings_repository.dart';

class ThemeController extends ChangeNotifier {
  final AppSettingsRepository _settingsRepository = AppSettingsRepository();

  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;

  bool get isDark => _themeMode == ThemeMode.dark;

  Future<void> load() async {
    _themeMode = await _settingsRepository.getThemeMode();
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();

    await _settingsRepository.setThemeMode(mode);
  }

  Future<void> toggle() async {
    await setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }
}
