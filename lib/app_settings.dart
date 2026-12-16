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
  static const _channel = MethodChannel('ludo/app');

  /// Plays a vibration pattern: [timings] are off/on pairs in ms, with a
  /// strength 1..255 for each "on". Falls back to Flutter's haptics where
  /// the native call isn't there (tests, other platforms).
  static Future<void> _buzz(List<int> timings, List<int> amplitudes, Future<void> Function() fallback) async {
    if (!AppSettings.haptics.value) return;
    try {
      await _channel.invokeMethod<void>('vibrate', {'timings': timings, 'amplitudes': amplitudes});
    } catch (_) {
      try {
        await fallback();
      } catch (_) {}
    }
  }

  static void tap() => _buzz(const [0, 15], const [0, 90], HapticFeedback.selectionClick);

  static void light() => _buzz(const [0, 25], const [0, 130], HapticFeedback.lightImpact);

  static void medium() => _buzz(const [0, 40], const [0, 190], HapticFeedback.mediumImpact);

  static void heavy() => _buzz(const [0, 70], const [0, 255], HapticFeedback.heavyImpact);

  /// A short celebratory pattern: three strong pulses then a long one.
  static Future<void> celebrate() => _buzz(
        const [0, 60, 90, 60, 90, 60, 120, 220],
        const [0, 255, 0, 200, 0, 255, 0, 255],
        HapticFeedback.heavyImpact,
      );
}
