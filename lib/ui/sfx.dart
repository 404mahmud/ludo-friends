import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/game_controller.dart';

/// Sound effects. Silent until [init] has run (so tests stay quiet), and
/// whenever the player has switched sound off.
abstract final class Sfx {
  static const _prefKey = 'soundOn';
  static final Map<String, AudioPool> _pools = {};

  /// Whether sound is on. Saved between launches.
  static final ValueNotifier<bool> on = ValueNotifier(true);

  /// Sounds stored as MP3 rather than WAV. The dice is a recording of a die
  /// rolling on wood (freesound community, via Pixabay); the rest were made
  /// for the game.
  static const _mp3 = {'dice'};

  static const _volumes = {
    'dice': 0.9,
    'step': 0.45,
    'capture': 1.0,
    'home': 0.8,
    'finish': 0.9,
    'pop': 0.7,
  };

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      on.value = prefs.getBool(_prefKey) ?? true;
      on.addListener(() => prefs.setBool(_prefKey, on.value));
      // Play alongside the player's own music instead of pausing it.
      final context = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();
      for (final name in _volumes.keys) {
        _pools[name] = await AudioPool.create(
          source: AssetSource('sounds/$name.${_mp3.contains(name) ? 'mp3' : 'wav'}'),
          maxPlayers: name == 'step' ? 4 : 2,
          audioContext: context,
        );
      }
    } catch (e) {
      debugPrint('Sound effects unavailable: $e');
    }
  }

  static void game(GameSound s) => play(switch (s) {
        GameSound.roll => 'dice',
        GameSound.step => 'step',
        GameSound.capture => 'capture',
        GameSound.home => 'home',
        GameSound.finish => 'finish',
        GameSound.reaction => 'pop',
      });

  static void play(String name) {
    if (!on.value) return;
    final pool = _pools[name];
    if (pool == null) return;
    pool.start(volume: _volumes[name]!).catchError((Object _) => () async {});
  }
}
