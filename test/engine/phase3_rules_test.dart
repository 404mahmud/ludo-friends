import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';

const red = PlayerColor.red;
const green = PlayerColor.green;
const yellow = PlayerColor.yellow;
const blue = PlayerColor.blue;
const base = Board.inBase;
const home = Board.homeProgress;

GameState position(Map<PlayerColor, List<int>> tokens, {PlayerColor turn = red}) {
  final players = tokens.keys.toList()..sort((a, b) => a.index.compareTo(b.index));
  return GameState(players: players, tokens: tokens, currentIndex: players.indexOf(turn));
}

void main() {
  group('quitting', () {
    test('in a 2-player game the other player wins at once', () {
      final s = GameState.newGame(playerCount: 2).apply(const ForfeitAction(yellow));
      expect(s.isOver, isTrue);
      expect(s.rankings, [red, yellow]);
    });

    test('works out of turn, and turns skip the player who left', () {
      var s = GameState.newGame(playerCount: 4).apply(const ForfeitAction(blue));
      expect(s.isOver, isFalse);
      expect(s.currentPlayer, green);
      s = s.apply(const RollAction(green, 3)); // no moves: turn passes
      s = s.apply(const RollAction(red, 3));
      expect(s.currentPlayer, yellow, reason: 'blue is skipped');
    });

    test('quitting on your own turn passes the dice on', () {
      final s = GameState.newGame(playerCount: 4).apply(const ForfeitAction(green));
      expect(s.currentPlayer, red);
      expect(s.phase, TurnPhase.roll);
    });

    test('tokens of a player who quits leave the board', () {
      final s = position({red: [5, 20, home, base], yellow: [3, base, base, base]})
          .apply(const ForfeitAction(red));
      expect(s.tokens[red], [base, base, base, base]);
    });

    test('final order: finishers, last one playing, then quitters latest first', () {
      var s = position({
        red: [home, home, home, 55],
        green: [10, base, base, base],
        yellow: [10, base, base, base],
        blue: [10, base, base, base],
      });
      s = s.apply(const ForfeitAction(blue));
      s = s.apply(const RollAction(red, 1)).apply(const MoveAction(red, 3)); // red 1st
      s = s.apply(const ForfeitAction(green));
      expect(s.isOver, isTrue);
      expect(s.rankings, [red, yellow, green, blue]);
    });

    test('cannot quit twice, or after finishing', () {
      final s = GameState.newGame(playerCount: 4).apply(const ForfeitAction(green));
      expect(() => s.apply(const ForfeitAction(green)), throwsA(isA<IllegalActionException>()));
    });

    test('quit and auto actions survive JSON', () {
      const actions = [ForfeitAction(red), RollAction(blue, 4, auto: true), MoveAction(blue, 2, auto: true)];
      for (final a in actions) {
        expect(GameAction.fromJson(a.toJson()), a);
      }
      expect(const RollAction(red, 4).toJson().containsKey('a'), isFalse);
    });
  });

  group('bot', () {
    GameState rolled(Map<PlayerColor, List<int>> tokens, int roll) =>
        position(tokens).apply(RollAction(red, roll));

    test('captures when it can', () {
      // Yellow progress 33 = square 7; red token 1 at 5 reaches it with a 2.
      final s = rolled({red: [30, 5, base, base], yellow: [33, base, base, base]}, 2);
      expect(Bot.chooseMove(s), 1);
    });

    test('gets a token home', () {
      final s = rolled({red: [10, 52, base, base], yellow: [base, base, base, base]}, 4);
      expect(Bot.chooseMove(s), 1);
    });

    test('brings a token out on a 6', () {
      final s = rolled({red: [10, base, base, base], yellow: [base, base, base, base]}, 6);
      expect(Bot.chooseMove(s), 1);
    });

    test('otherwise advances the leading token', () {
      final s = rolled({red: [10, 20, base, base], yellow: [base, base, base, base]}, 2);
      expect(Bot.chooseMove(s), 1);
    });

    test('prefers landing on a safe square', () {
      // 10 + 3 = square 13, a start square; 20 + 3 = square 23, exposed.
      final s = rolled({red: [10, 20, base, base], yellow: [base, base, base, base]}, 3);
      expect(Bot.chooseMove(s), 0);
    });
  });
}
