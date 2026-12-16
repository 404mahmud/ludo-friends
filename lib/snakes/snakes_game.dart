import '../engine/engine.dart';

/// The Snake Ludo board: squares 1..100 laid out in a 10 x 10 grid that
/// snakes back and forth (1 bottom left, 100 top left), with snakes that
/// bite you down and ladders that lift you up.
abstract final class SnakesBoard {
  static const last = 100;

  /// Snake head -> tail.
  static const snakes = <int, int>{
    17: 7,
    47: 26,
    62: 19,
    64: 60,
    82: 43,
    89: 53,
    95: 24,
    98: 78,
  };

  /// Ladder foot -> top.
  static const ladders = <int, int>{
    4: 14,
    9: 31,
    20: 38,
    28: 84,
    40: 59,
    51: 67,
    63: 81,
    71: 91,
  };

  /// Column (0 = left) and row (0 = top) of square [n].
  static (int col, int row) cell(int n) {
    final r = (n - 1) ~/ 10; // 0 = bottom row
    final c = r.isEven ? (n - 1) % 10 : 9 - (n - 1) % 10;
    return (c, 9 - r);
  }

  /// Where a snake or ladder at [n] takes you, if there is one.
  static int? jump(int n) => snakes[n] ?? ladders[n];
}

/// What one roll did to the player who rolled.
enum SnakesMoveKind {
  move,
  climb,
  bite,

  /// Would overshoot 100: no move.
  bounce,

  /// Still off the board and didn't roll the 1 needed to start.
  needOne,
  win,
}

typedef SnakesMove = ({PlayerColor player, int roll, int from, int landed, int to, SnakesMoveKind kind});

/// The whole game at one moment. Immutable: [roll] returns the next state.
///
/// Rules: everyone starts off the board (0) and needs a 1 to come on, to
/// square 1. Then roll and move forward; land on a ladder's foot to climb
/// it, on a snake's head to slide down it. You must land on 100 exactly (a
/// roll that would overshoot is lost). Every roll passes the turn, a 6
/// included. The first to reach 100 wins; the rest are ranked by how far
/// they got. Online, a player may quit; if only one is left, they win.
class SnakesState {
  const SnakesState({
    required this.players,
    required this.positions,
    this.turn = 0,
    this.winner,
    this.lastMove,
    this.forfeited = const [],
  });

  factory SnakesState.newGame({required int playerCount}) {
    assert(playerCount >= 2 && playerCount <= 4);
    return SnakesState.start(seatsFor(playerCount));
  }

  /// A fresh game for these seats, in turn order.
  factory SnakesState.start(List<PlayerColor> players) =>
      SnakesState(players: players, positions: {for (final p in players) p: 0});

  /// Rebuild an online game from its seats and every action so far.
  factory SnakesState.replay(List<PlayerColor> players, List<GameAction> actions) =>
      actions.fold(SnakesState.start(players), (s, a) => s.apply(a));

  /// Seats for a game of [count]: red and yellow face each other first.
  static List<PlayerColor> seatsFor(int count) =>
      const [PlayerColor.red, PlayerColor.yellow, PlayerColor.blue, PlayerColor.green].take(count).toList();

  final List<PlayerColor> players;

  /// Square each player is on (0 = not on the board yet).
  final Map<PlayerColor, int> positions;
  final int turn;
  final PlayerColor? winner;
  final SnakesMove? lastMove;

  /// Players who quit, in the order they left.
  final List<PlayerColor> forfeited;

  PlayerColor get current => players[turn];
  bool get isOver => winner != null;

  /// Players still in the game.
  List<PlayerColor> get active => players.where((p) => !forfeited.contains(p)).toList();

  /// Winner first, then everyone still playing by how far along they are,
  /// then those who quit.
  List<PlayerColor> get rankings {
    final rest = active.where((p) => p != winner).toList()
      ..sort((a, b) => positions[b]!.compareTo(positions[a]!));
    return [?winner, ...rest, ...forfeited.reversed];
  }

  /// The next seat after [from] that is still playing.
  int _nextTurn(int from, List<PlayerColor> gone) {
    var i = from;
    for (var k = 0; k < players.length; k++) {
      i = (i + 1) % players.length;
      if (!gone.contains(players[i])) return i;
    }
    return from;
  }

  /// Apply an online action: a roll (which also moves) or someone quitting.
  SnakesState apply(GameAction action) => switch (action) {
        RollAction(:final player, :final value) => player == current && !isOver
            ? roll(value)
            : throw StateError('$player rolled out of turn'),
        ForfeitAction(:final player) => forfeit(player),
        MoveAction() => throw StateError('Snake Ludo has no token moves'),
      };

  /// [p] leaves the game. If only one player is left, they win.
  SnakesState forfeit(PlayerColor p) {
    if (isOver || forfeited.contains(p) || !players.contains(p)) {
      throw StateError('$p cannot quit now');
    }
    final gone = [...forfeited, p];
    final left = players.where((x) => !gone.contains(x)).toList();
    return SnakesState(
      players: players,
      positions: positions,
      turn: current == p ? _nextTurn(turn, gone) : turn,
      winner: left.length == 1 ? left.single : null,
      lastMove: lastMove,
      forfeited: gone,
    );
  }

  /// The current player rolls [value].
  SnakesState roll(int value) {
    assert(!isOver && value >= 1 && value <= 6);
    final p = current;
    final from = positions[p]!;
    final landed = from + value;
    SnakesMove move;
    var to = from;
    if (from == 0 && value != 1) {
      move = (player: p, roll: value, from: from, landed: from, to: from, kind: SnakesMoveKind.needOne);
    } else if (landed > SnakesBoard.last) {
      move = (player: p, roll: value, from: from, landed: from, to: from, kind: SnakesMoveKind.bounce);
    } else {
      to = SnakesBoard.jump(landed) ?? landed;
      final kind = to == SnakesBoard.last
          ? SnakesMoveKind.win
          : to > landed
              ? SnakesMoveKind.climb
              : to < landed
                  ? SnakesMoveKind.bite
                  : SnakesMoveKind.move;
      move = (player: p, roll: value, from: from, landed: landed, to: to, kind: kind);
    }
    final won = to == SnakesBoard.last;
    return SnakesState(
      players: players,
      positions: {...positions, p: to},
      turn: won ? turn : _nextTurn(turn, forfeited),
      winner: won ? p : null,
      lastMove: move,
      forfeited: forfeited,
    );
  }
}
