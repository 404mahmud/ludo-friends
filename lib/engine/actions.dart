import 'board.dart';

/// A single thing a player does. A game is fully described by its starting
/// players plus the ordered list of actions, which is what we sync online.
sealed class GameAction {
  const GameAction(this.player, {this.auto = false});

  final PlayerColor player;

  /// Played automatically on behalf of [player] because they were away.
  final bool auto;

  Map<String, dynamic> toJson();

  Map<String, dynamic> _base(String type) =>
      {'t': type, 'p': player.name, if (auto) 'a': true};

  static GameAction fromJson(Map<String, dynamic> json) {
    final player = PlayerColor.values.byName(json['p'] as String);
    final auto = json['a'] == true;
    return switch (json['t']) {
      'roll' => RollAction(player, json['v'] as int, auto: auto),
      'move' => MoveAction(player, json['i'] as int, auto: auto),
      'quit' => ForfeitAction(player),
      _ => throw FormatException('Unknown action: $json'),
    };
  }
}

/// The dice came up [value] for [player]. The value is supplied from outside
/// (local RNG, or the rolling player's device online) so the engine stays
/// deterministic and replayable.
final class RollAction extends GameAction {
  const RollAction(super.player, this.value, {super.auto});

  final int value;

  @override
  Map<String, dynamic> toJson() => {..._base('roll'), 'v': value};

  @override
  bool operator ==(Object other) =>
      other is RollAction && other.player == player && other.value == value && other.auto == auto;

  @override
  int get hashCode => Object.hash('roll', player, value, auto);

  @override
  String toString() => 'Roll(${player.name}, $value${auto ? ', auto' : ''})';
}

/// [player] moves their token number [tokenIndex] (0-3) by the last roll.
final class MoveAction extends GameAction {
  const MoveAction(super.player, this.tokenIndex, {super.auto});

  final int tokenIndex;

  @override
  Map<String, dynamic> toJson() => {..._base('move'), 'i': tokenIndex};

  @override
  bool operator ==(Object other) =>
      other is MoveAction &&
      other.player == player &&
      other.tokenIndex == tokenIndex &&
      other.auto == auto;

  @override
  int get hashCode => Object.hash('move', player, tokenIndex, auto);

  @override
  String toString() => 'Move(${player.name}, $tokenIndex${auto ? ', auto' : ''})';
}

/// [player] quits. Allowed at any time, not only on their turn. Their tokens
/// leave the board and they are ranked below everyone still playing.
final class ForfeitAction extends GameAction {
  const ForfeitAction(super.player);

  @override
  Map<String, dynamic> toJson() => _base('quit');

  @override
  bool operator ==(Object other) => other is ForfeitAction && other.player == player;

  @override
  int get hashCode => Object.hash('quit', player);

  @override
  String toString() => 'Forfeit(${player.name})';
}
