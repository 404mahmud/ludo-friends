import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';

extension PlayerColorStyle on PlayerColor {
  Color get color => switch (this) {
        PlayerColor.red => const Color(0xFFE53935),
        PlayerColor.green => const Color(0xFF43A047),
        PlayerColor.yellow => const Color(0xFFFBC02D),
        PlayerColor.blue => const Color(0xFF1E88E5),
      };

  Color get light => Color.lerp(color, Colors.white, 0.65)!;
  Color get dark => Color.lerp(color, Colors.black, 0.35)!;

  String get label => '${name[0].toUpperCase()}${name.substring(1)}';
}

const List<String> ordinals = ['1st', '2nd', '3rd', '4th'];
