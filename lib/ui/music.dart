import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';

/// Calm background music, looped quietly. It follows the player's music
/// setting and pauses whenever the app is not on screen.
abstract final class Music {
  static AudioPlayer? _player;
  static bool _foreground = true;
  static const _volume = 0.28;

  static Future<void> init() async {
    try {
      final p = AudioPlayer(playerId: 'music');
      await p.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
      await p.setReleaseMode(ReleaseMode.loop);
      await p.setVolume(_volume);
      await p.setSource(AssetSource('music/ambient.wav'));
      _player = p;
      AppSettings.music.addListener(_sync);
      AppLifecycleListener(
        onStateChange: (s) => _setForeground(s == AppLifecycleState.resumed || s == AppLifecycleState.inactive),
      );
      _sync();
    } catch (e) {
      debugPrint('Music unavailable: $e');
    }
  }

  static void _setForeground(bool v) {
    _foreground = v;
    _sync();
  }

  static void _sync() {
    final p = _player;
    if (p == null) return;
    final play = AppSettings.music.value && _foreground;
    (play ? p.resume() : p.pause()).catchError((Object _) {});
  }
}
