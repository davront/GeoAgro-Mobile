import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;
import 'app_theme.dart';

/// Theme mode storage key
const String _themeModeKey = 'theme_mode';

/// Theme provider for managing app theme
/// По умолчанию — как в системе. Сохранённый режим читается в setup()
/// через [preload] до runApp, поэтому первый кадр без вспышки.
class AppThemeProvider extends ChangeNotifier {
  static ThemeMode _initialMode = ThemeMode.system;

  ThemeMode _themeMode = _initialMode;

  static Future<void> preload() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _initialMode = switch (prefs.getString(_themeModeKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (e) {
      developer.log('Error loading theme mode: $e');
    }
  }

  ThemeMode get themeMode => _themeMode;

  /// Get current theme data based on theme mode and system brightness
  ThemeData getTheme(Brightness brightness) {
    if (_themeMode == ThemeMode.dark || 
        (_themeMode == ThemeMode.system && brightness == Brightness.dark)) {
      return AppTheme.dark;
    }
    return AppTheme.light;
  }

  /// Set theme mode
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _saveThemeMode();
  }

  /// Save theme mode to storage
  Future<void> _saveThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String modeString;
      switch (_themeMode) {
        case ThemeMode.light:
          modeString = 'light';
          break;
        case ThemeMode.dark:
          modeString = 'dark';
          break;
        case ThemeMode.system:
          modeString = 'system';
          break;
      }
      await prefs.setString(_themeModeKey, modeString);
    } catch (e) {
      developer.log('Error saving theme mode: $e');
    }
  }
}

