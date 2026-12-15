import 'board.dart';

/// A single thing a player does. A game is fully described by its starting
/// players plus the ordered list of actions, which is what we sync online.
sealed class GameAction {
  const GameAction(this.player);

  final PlayerColor player;

  Map<String, dynamic> toJson();

  static GameAction fromJson(Map<String, dynamic> json) {
    final player = PlayerColor.values.byName(json['p'] as String);
    return switch (json['t']) {
      'roll' => RollAction(player, json['v'] as int),
      'move' => MoveAction(player, json['i'] as int),
      _ => throw FormatException('Unknown action: $json'),
    };
  }
}

/// The dice came up [value] for [player]. The value is supplied from outside
/// (local RNG, or the rolling player's device online) so the engine stays
/// deterministic and replayable.
final class RollAction extends GameAction {
  const RollAction(super.player, this.value);

  final int value;

  @override
  Map<String, dynamic> toJson() => {'t': 'roll', 'p': player.name, 'v': value};

  @override
  bool operator ==(Object other) =>
      other is RollAction && other.player == player && other.value == value;

  @override
  int get hashCode => Object.hash('roll', player, value);

  @override
  String toString() => 'Roll(${player.name}, $value)';
}

/// [player] moves their token number [tokenIndex] (0-3) by the last roll.
final class MoveAction extends GameAction {
  const MoveAction(super.player, this.tokenIndex);

  final int tokenIndex;

  @override
  Map<String, dynamic> toJson() => {'t': 'move', 'p': player.name, 'i': tokenIndex};

  @override
  bool operator ==(Object other) =>
      other is MoveAction && other.player == player && other.tokenIndex == tokenIndex;

  @override
  int get hashCode => Object.hash('move', player, tokenIndex);

  @override
  String toString() => 'Move(${player.name}, $tokenIndex)';
}
