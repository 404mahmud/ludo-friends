import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';

const red = PlayerColor.red;
const green = PlayerColor.green;
const yellow = PlayerColor.yellow;
const blue = PlayerColor.blue;
const base = Board.inBase;
const home = Board.homeProgress;

/// Build a mid-game position where it's [turn]'s go to roll.
GameState position(Map<PlayerColor, List<int>> tokens, {PlayerColor turn = red}) {
  final players = tokens.keys.toList()..sort((a, b) => a.index.compareTo(b.index));
  return GameState(players: players, tokens: tokens, currentIndex: players.indexOf(turn));
}

void main() {
  group('setup', () {
    test('two players sit opposite: red and yellow', () {
      final s = GameState.newGame(playerCount: 2);
      expect(s.players, [red, yellow]);
      expect(s.currentPlayer, red);
      expect(s.tokens[red], [base, base, base, base]);
    });

    test('four players go clockwise', () {
      expect(GameState.newGame().players, [green, red, blue, yellow]);
    });

    test('rejects bad player counts', () {
      expect(() => GameState.newGame(playerCount: 1), throwsArgumentError);
      expect(() => GameState.newGame(colors: [red, red]), throwsArgumentError);
    });
  });

  group('leaving base', () {
    test('a non-6 with everyone in base passes the turn', () {
      final s = GameState.newGame(playerCount: 2).apply(const RollAction(red, 4));
      expect(s.currentPlayer, yellow);
      expect(s.phase, TurnPhase.roll);
      expect(s.lastRoll, 4);
    });

    test('a 6 lets a token out onto the start square, then roll again', () {
      var s = GameState.newGame(playerCount: 2).apply(const RollAction(red, 6));
      expect(s.phase, TurnPhase.move);
      expect(s.legalMoves(), [0, 1, 2, 3]);
      s = s.apply(const MoveAction(red, 2));
      expect(s.tokens[red], [base, base, 0, base]);
      expect(s.currentPlayer, red);
      expect(s.phase, TurnPhase.roll);
    });
  });

  group('sixes', () {
    test('third 6 in a row forfeits the turn', () {
      var s = position({red: [10, base, base, base], yellow: [base, base, base, base]});
      s = s.apply(const RollAction(red, 6)).apply(const MoveAction(red, 0));
      s = s.apply(const RollAction(red, 6)).apply(const MoveAction(red, 0));
      s = s.apply(const RollAction(red, 6));
      expect(s.currentPlayer, yellow);
      expect(s.tokens[red], [22, base, base, base]);
    });

    test('streak resets after a non-6', () {
      var s = position({red: [10, base, base, base], yellow: [base, base, base, base]});
      s = s.apply(const RollAction(red, 6)).apply(const MoveAction(red, 0));
      expect(s.sixesInRow, 1);
      s = s.apply(const RollAction(red, 2)).apply(const MoveAction(red, 0));
      expect(s.sixesInRow, 0);
      expect(s.currentPlayer, yellow);
    });
  });

  group('captures', () {
    // Yellow starts at square 26, so yellow progress 33 is square (26+33)%52 = 7.
    test('landing on an opponent sends it home and grants a roll', () {
      var s = position({red: [5, base, base, base], yellow: [33, base, base, base]});
      s = s.apply(const RollAction(red, 2)).apply(const MoveAction(red, 0));
      expect(s.tokens[yellow], [base, base, base, base]);
      expect(s.tokens[red]![0], 7);
      expect(s.currentPlayer, red);
      expect(s.phase, TurnPhase.roll);
    });

    test('no capture on a star square', () {
      // Red starts at 13: progress 8 = square 21, a star. Yellow starts at
      // 39: progress 34 = square 21 too.
      var s = position({red: [5, base, base, base], yellow: [34, base, base, base]});
      s = s.apply(const RollAction(red, 3)).apply(const MoveAction(red, 0));
      expect(s.tokens[yellow]![0], 34);
      expect(s.currentPlayer, yellow);
    });

    test('there are eight safe squares', () {
      expect(Board.safeSquares, hasLength(8));
      for (final start in [0, 13, 26, 39]) {
        expect(Board.isSafe(start), isTrue);
        expect(Board.isSafe(start + 8), isTrue);
        expect(Board.isSafe(start + 1), isFalse);
      }
    });

    test('no capture on a start square', () {
      // Square 26 is yellow's start; red progress 26 lands there.
      var s = position({red: [24, base, base, base], yellow: [0, base, base, base]});
      s = s.apply(const RollAction(red, 2)).apply(const MoveAction(red, 0));
      expect(s.tokens[yellow]![0], 0);
    });

    test('tokens in the home column cannot be captured', () {
      // Red progress 51 is in red's home column, not on the shared track.
      expect(Board.trackSquare(red, 51), isNull);
    });

    test('wraps around the track correctly', () {
      // Blue starts at 26; blue progress 46 = square 20 (past the wrap).
      // Red starts at 13; red at 5 rolls 2 to reach square 20.
      var s = position({red: [5, base, base, base], blue: [46, base, base, base]});
      s = s.apply(const RollAction(red, 2)).apply(const MoveAction(red, 0));
      expect(s.tokens[blue]![0], base);
    });
  });

  group('home stretch', () {
    test('overshooting home is not allowed', () {
      var s = position({red: [54, base, base, base], yellow: [base, base, base, base]});
      s = s.apply(const RollAction(red, 3));
      expect(s.currentPlayer, yellow, reason: 'no legal move, turn passes');
    });

    test('exact roll reaches home and grants a roll', () {
      var s = position({red: [53, base, base, base], yellow: [base, base, base, base]});
      s = s.apply(const RollAction(red, 3)).apply(const MoveAction(red, 0));
      expect(s.tokens[red]![0], home);
      expect(s.currentPlayer, red);
    });

    test('only movable tokens are legal', () {
      final s = position({red: [54, 10, base, home], yellow: [base, base, base, base]})
          .apply(const RollAction(red, 3));
      expect(s.legalMoves(), [1]);
    });
  });

  group('winning', () {
    test('two-player game ends when one player finishes', () {
      var s = position({red: [home, home, home, 55], yellow: [3, base, base, base]});
      s = s.apply(const RollAction(red, 1)).apply(const MoveAction(red, 3));
      expect(s.isOver, isTrue);
      expect(s.rankings, [red, yellow]);
      expect(() => s.apply(const RollAction(yellow, 2)), throwsA(isA<IllegalActionException>()));
    });

    test('four-player game continues and skips finished players', () {
      var s = position({
        red: [home, home, home, 55],
        green: [10, base, base, base],
        yellow: [10, base, base, base],
        blue: [10, base, base, base],
      });
      s = s.apply(const RollAction(red, 1)).apply(const MoveAction(red, 3));
      expect(s.isOver, isFalse);
      expect(s.rankings, [red]);
      expect(s.currentPlayer, blue, reason: 'finishing gives no bonus roll');

      // Go round once: red must be skipped.
      s = s.apply(const RollAction(blue, 1)).apply(const MoveAction(blue, 0));
      s = s.apply(const RollAction(yellow, 1)).apply(const MoveAction(yellow, 0));
      s = s.apply(const RollAction(green, 1)).apply(const MoveAction(green, 0));
      expect(s.currentPlayer, blue);
    });
  });

  group('validation', () {
    test('wrong player cannot act', () {
      final s = GameState.newGame(playerCount: 2);
      expect(() => s.apply(const RollAction(yellow, 3)), throwsA(isA<IllegalActionException>()));
    });

    test('cannot move before rolling or roll before moving', () {
      var s = position({red: [5, base, base, base], yellow: [base, base, base, base]});
      expect(() => s.apply(const MoveAction(red, 0)), throwsA(isA<IllegalActionException>()));
      s = s.apply(const RollAction(red, 2));
      expect(() => s.apply(const RollAction(red, 2)), throwsA(isA<IllegalActionException>()));
      expect(() => s.apply(const MoveAction(red, 1)), throwsA(isA<IllegalActionException>()));
    });

    test('dice must be 1-6', () {
      final s = GameState.newGame(playerCount: 2);
      expect(() => s.apply(const RollAction(red, 7)), throwsA(isA<IllegalActionException>()));
    });
  });

  group('online sync', () {
    test('actions round-trip through JSON', () {
      const actions = [RollAction(red, 6), MoveAction(red, 2)];
      for (final a in actions) {
        expect(GameAction.fromJson(a.toJson()), a);
      }
    });

    test('replaying the action log rebuilds the same state', () {
      final log = [
        const RollAction(red, 6),
        const MoveAction(red, 0),
        const RollAction(red, 4),
        const MoveAction(red, 0),
        const RollAction(yellow, 2),
      ];
      final s = GameState.replay([red, yellow], log.map((a) => GameAction.fromJson(a.toJson())));
      expect(s.tokens[red], [4, base, base, base]);
      expect(s.currentPlayer, red);
    });
  });
}
