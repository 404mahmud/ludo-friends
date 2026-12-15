import 'actions.dart';
import 'board.dart';

enum TurnPhase { roll, move, gameOver }

class IllegalActionException implements Exception {
  IllegalActionException(this.message);
  final String message;
  @override
  String toString() => 'IllegalActionException: $message';
}

/// Immutable snapshot of a game. Apply actions with [apply] to get the next one.
///
/// Rules:
/// * A 6 is needed to bring a token out of base.
/// * Rolling a 6 gives another roll; a third 6 in a row forfeits the turn.
/// * Capturing a token, or getting a token home, also gives another roll.
/// * Start and star squares are safe: no captures there.
/// * A token needs the exact count to reach home.
/// * Play continues until one player is left, to decide every place.
class GameState {
  GameState({
    required this.players,
    required Map<PlayerColor, List<int>> tokens,
    this.currentIndex = 0,
    this.phase = TurnPhase.roll,
    this.lastRoll,
    this.sixesInRow = 0,
    this.rankings = const [],
    this.forfeited = const [],
  }) : tokens = {
          for (final e in tokens.entries) e.key: List.unmodifiable(e.value),
        };

  /// New game. Two players sit opposite each other (red vs yellow);
  /// otherwise pass the colours wanted. Turn order is always clockwise.
  factory GameState.newGame({int playerCount = 4, List<PlayerColor>? colors}) {
    final seats = colors ??
        switch (playerCount) {
          2 => [PlayerColor.red, PlayerColor.yellow],
          3 => [PlayerColor.red, PlayerColor.green, PlayerColor.yellow],
          4 => PlayerColor.values,
          _ => throw ArgumentError('Ludo needs 2 to 4 players'),
        };
    if (seats.length < 2 || seats.length > 4 || seats.toSet().length != seats.length) {
      throw ArgumentError('Need 2-4 distinct colours, got $seats');
    }
    final ordered = [...seats]..sort((a, b) => a.index.compareTo(b.index));
    return GameState(
      players: List.unmodifiable(ordered),
      tokens: {
        for (final c in ordered) c: List.filled(Board.tokensPerPlayer, Board.inBase),
      },
    );
  }

  /// Rebuild a game from its starting colours and action history.
  factory GameState.replay(List<PlayerColor> colors, Iterable<GameAction> actions) =>
      actions.fold(GameState.newGame(colors: colors), (s, a) => s.apply(a));

  final List<PlayerColor> players;
  final Map<PlayerColor, List<int>> tokens;
  final int currentIndex;
  final TurnPhase phase;
  final int? lastRoll;
  final int sixesInRow;

  /// Players in the order they finished (1st, 2nd, ...). Once the game is
  /// over this is the full final order, players who quit at the bottom.
  final List<PlayerColor> rankings;

  /// Players who quit, in the order they left.
  final List<PlayerColor> forfeited;

  /// Players still racing: not finished and not quit.
  List<PlayerColor> get active =>
      players.where((p) => !rankings.contains(p) && !forfeited.contains(p)).toList();

  PlayerColor get currentPlayer => players[currentIndex];
  bool get isOver => phase == TurnPhase.gameOver;

  /// Token indices the current player may move with [lastRoll].
  List<int> legalMoves() {
    if (phase != TurnPhase.move) return const [];
    final mine = tokens[currentPlayer]!;
    return [
      for (var i = 0; i < mine.length; i++)
        if (Board.target(mine[i], lastRoll!) != null) i,
    ];
  }

  GameState apply(GameAction action) {
    if (isOver) throw IllegalActionException('Game is over');
    if (action is ForfeitAction) return _forfeit(action.player);
    if (action.player != currentPlayer) {
      throw IllegalActionException(
          'It is ${currentPlayer.name}\'s turn, not ${action.player.name}\'s');
    }
    return switch (action) {
      RollAction(:final value) => _roll(value),
      MoveAction(:final tokenIndex) => _move(tokenIndex),
      ForfeitAction() => throw StateError('handled above'),
    };
  }

  GameState _forfeit(PlayerColor p) {
    if (!active.contains(p)) {
      throw IllegalActionException('${p.name} is not playing any more');
    }
    final next = {for (final e in tokens.entries) e.key: [...e.value]};
    next[p] = List.filled(Board.tokensPerPlayer, Board.inBase); // off the board
    final quit = _copy(tokens: next, forfeited: [...forfeited, p]);
    final left = quit.active;
    if (left.length <= 1) return quit._finish(left);
    return p == currentPlayer ? quit._nextTurn(lastRoll: lastRoll ?? 0) : quit;
  }

  /// End the game: finishers in order, then whoever is left, then players
  /// who quit (the first to quit comes last).
  GameState _finish(List<PlayerColor> stillPlaying) => _copy(
        phase: TurnPhase.gameOver,
        rankings: [...rankings, ...stillPlaying, ...forfeited.reversed],
      );

  GameState _roll(int value) {
    if (phase != TurnPhase.roll) throw IllegalActionException('Must move a token first');
    if (value < 1 || value > 6) throw IllegalActionException('Bad dice value $value');

    final sixes = value == 6 ? sixesInRow + 1 : 0;
    if (sixes == 3) return _nextTurn(lastRoll: value); // three 6s: turn forfeited

    final rolled = _copy(phase: TurnPhase.move, lastRoll: value, sixesInRow: sixes);
    return rolled.legalMoves().isEmpty ? _nextTurn(lastRoll: value) : rolled;
  }

  GameState _move(int index) {
    if (phase != TurnPhase.move) throw IllegalActionException('Must roll first');
    if (!legalMoves().contains(index)) throw IllegalActionException('Token $index cannot move');

    final me = currentPlayer;
    final roll = lastRoll!;
    final next = {for (final e in tokens.entries) e.key: [...e.value]};
    final target = Board.target(next[me]![index], roll)!;
    next[me]![index] = target;

    var captured = false;
    final square = Board.trackSquare(me, target);
    if (square != null && !Board.isSafe(square)) {
      for (final other in players.where((p) => p != me)) {
        final theirs = next[other]!;
        for (var j = 0; j < theirs.length; j++) {
          if (Board.trackSquare(other, theirs[j]) == square) {
            theirs[j] = Board.inBase;
            captured = true;
          }
        }
      }
    }

    final reachedHome = target == Board.homeProgress;
    final finished = next[me]!.every((p) => p == Board.homeProgress);
    final ranks = finished ? [...rankings, me] : rankings;
    final moved = _copy(tokens: next, rankings: ranks);

    final remaining = moved.active;
    if (remaining.length <= 1) return moved._finish(remaining);

    final bonus = !finished && (roll == 6 || captured || reachedHome);
    return bonus ? moved._copy(phase: TurnPhase.roll) : moved._nextTurn(lastRoll: roll);
  }

  /// Hand the dice to the next player clockwise who is still playing.
  GameState _nextTurn({required int lastRoll}) {
    final stillIn = active;
    var i = currentIndex;
    do {
      i = (i + 1) % players.length;
    } while (!stillIn.contains(players[i]));
    return GameState(
      players: players,
      tokens: tokens,
      currentIndex: i,
      phase: TurnPhase.roll,
      lastRoll: lastRoll,
      sixesInRow: 0,
      rankings: rankings,
      forfeited: forfeited,
    );
  }

  GameState _copy({
    Map<PlayerColor, List<int>>? tokens,
    TurnPhase? phase,
    int? lastRoll,
    int? sixesInRow,
    List<PlayerColor>? rankings,
    List<PlayerColor>? forfeited,
  }) =>
      GameState(
        players: players,
        tokens: tokens ?? this.tokens,
        currentIndex: currentIndex,
        phase: phase ?? this.phase,
        lastRoll: lastRoll ?? this.lastRoll,
        sixesInRow: sixesInRow ?? this.sixesInRow,
        rankings: List.unmodifiable(rankings ?? this.rankings),
        forfeited: List.unmodifiable(forfeited ?? this.forfeited),
      );
}
