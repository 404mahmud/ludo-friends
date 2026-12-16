import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's language choice. [system] follows the phone.
enum AppLanguage { system, en, bn }

/// Player preferences, saved between launches. Each one is a
/// [ValueNotifier] so the screens rebuild when it changes.
abstract final class AppSettings {
  static final language = ValueNotifier(AppLanguage.system);
  static final themeMode = ValueNotifier(ThemeMode.system);
  static final music = ValueNotifier(true);
  static final haptics = ValueNotifier(true);

  /// Loads saved choices and starts saving changes. Without this (as in
  /// tests) the defaults stay in place.
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      language.value = AppLanguage.values.asNameMap()[prefs.getString('language')] ?? AppLanguage.system;
      themeMode.value = ThemeMode.values.asNameMap()[prefs.getString('themeMode')] ?? ThemeMode.system;
      music.value = prefs.getBool('music') ?? true;
      haptics.value = prefs.getBool('haptics') ?? true;
      language.addListener(() => prefs.setString('language', language.value.name));
      themeMode.addListener(() => prefs.setString('themeMode', themeMode.value.name));
      music.addListener(() => prefs.setBool('music', music.value));
      haptics.addListener(() => prefs.setBool('haptics', haptics.value));
    } catch (e) {
      debugPrint('Settings unavailable: $e');
    }
  }

  /// The language actually in use.
  static AppLanguage get effectiveLanguage {
    if (language.value != AppLanguage.system) return language.value;
    return PlatformDispatcher.instance.locale.languageCode == 'bn' ? AppLanguage.bn : AppLanguage.en;
  }

  static Locale get locale => Locale(effectiveLanguage.name);
}

/// Vibration feedback, respecting the player's setting.
abstract final class Haptics {
  static void tap() {
    if (AppSettings.haptics.value) HapticFeedback.selectionClick();
  }

  static void light() {
    if (AppSettings.haptics.value) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (AppSettings.haptics.value) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (AppSettings.haptics.value) HapticFeedback.heavyImpact();
  }

  /// A short celebratory pattern.
  static Future<void> celebrate() async {
    if (!AppSettings.haptics.value) return;
    for (var i = 0; i < 3; i++) {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
  }
}
