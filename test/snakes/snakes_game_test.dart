import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/snakes/snakes_game.dart';

SnakesState at(Map<PlayerColor, int> pos, {int turn = 0}) =>
    SnakesState(players: pos.keys.toList(), positions: pos, turn: turn);

void main() {
  test('squares snake back and forth, 1 bottom left and 100 top left', () {
    expect(SnakesBoard.cell(1), (0, 9));
    expect(SnakesBoard.cell(10), (9, 9));
    expect(SnakesBoard.cell(11), (9, 8));
    expect(SnakesBoard.cell(20), (0, 8));
    expect(SnakesBoard.cell(91), (9, 0));
    expect(SnakesBoard.cell(100), (0, 0));
  });

  test('snakes go down, ladders go up, and none start where another ends', () {
    for (final e in SnakesBoard.snakes.entries) {
      expect(e.value, lessThan(e.key));
    }
    for (final e in SnakesBoard.ladders.entries) {
      expect(e.value, greaterThan(e.key));
    }
    final starts = {...SnakesBoard.snakes.keys, ...SnakesBoard.ladders.keys};
    final ends = {...SnakesBoard.snakes.values, ...SnakesBoard.ladders.values};
    expect(starts.intersection(ends), isEmpty);
    expect(starts, isNot(contains(SnakesBoard.last)));
  });

  test('new game: everyone off the board, red first', () {
    final s = SnakesState.newGame(playerCount: 3);
    expect(s.players, [PlayerColor.red, PlayerColor.yellow, PlayerColor.blue]);
    expect(s.positions.values, everyElement(0));
    expect(s.current, PlayerColor.red);
  });

  test('you need a 1 to come onto the board', () {
    var s = SnakesState.newGame(playerCount: 2).roll(5);
    expect(s.positions[PlayerColor.red], 0);
    expect(s.lastMove!.kind, SnakesMoveKind.needOne);
    expect(s.current, PlayerColor.yellow);
    s = s.roll(1);
    expect(s.positions[PlayerColor.yellow], 1);
    expect(s.lastMove!.kind, SnakesMoveKind.move);
  });

  test('a plain move passes the turn', () {
    final s = at({PlayerColor.red: 1, PlayerColor.yellow: 0}).roll(2);
    expect(s.positions[PlayerColor.red], 3);
    expect(s.lastMove!.kind, SnakesMoveKind.move);
    expect(s.current, PlayerColor.yellow);
  });

  test('a six does not roll again', () {
    final s = at({PlayerColor.red: 1, PlayerColor.yellow: 0}).roll(6);
    expect(s.positions[PlayerColor.red], 7);
    expect(s.current, PlayerColor.yellow);
  });

  test('ladders lift you up', () {
    final s = at({PlayerColor.red: 1, PlayerColor.yellow: 0}).roll(3);
    expect(s.positions[PlayerColor.red], 14);
    expect(s.lastMove!.landed, 4);
    expect(s.lastMove!.kind, SnakesMoveKind.climb);
  });

  test('snakes bite you down', () {
    final s = at({PlayerColor.red: 93, PlayerColor.yellow: 0}).roll(2);
    expect(s.positions[PlayerColor.red], 24);
    expect(s.lastMove!.kind, SnakesMoveKind.bite);
  });

  test('overshooting 100 loses the roll', () {
    final s = at({PlayerColor.red: 97, PlayerColor.yellow: 0}).roll(5);
    expect(s.positions[PlayerColor.red], 97);
    expect(s.lastMove!.kind, SnakesMoveKind.bounce);
    expect(s.current, PlayerColor.yellow);
  });

  test('landing on 100 exactly wins, the rest ranked by position', () {
    final s = at({PlayerColor.red: 10, PlayerColor.yellow: 96, PlayerColor.blue: 50}, turn: 1).roll(4);
    expect(s.isOver, isTrue);
    expect(s.winner, PlayerColor.yellow);
    expect(s.rankings, [PlayerColor.yellow, PlayerColor.blue, PlayerColor.red]);
    expect(s.lastMove!.kind, SnakesMoveKind.win);
  });

  test('replaying online actions gives the same game', () {
    final s = SnakesState.replay(
      [PlayerColor.green, PlayerColor.red],
      [
        const RollAction(PlayerColor.green, 1),
        const RollAction(PlayerColor.red, 6),
        const RollAction(PlayerColor.green, 3),
        const RollAction(PlayerColor.red, 1),
      ],
    );
    expect(s.positions[PlayerColor.green], 14); // 1, then 4: up the ladder
    expect(s.positions[PlayerColor.red], 1);
    expect(s.current, PlayerColor.green);
    expect(() => s.apply(const RollAction(PlayerColor.red, 3)), throwsStateError);
  });

  test('a player who quits is skipped; the last one left wins', () {
    var s = SnakesState.newGame(playerCount: 3).forfeit(PlayerColor.yellow);
    expect(s.current, PlayerColor.red);
    s = s.roll(1);
    expect(s.current, PlayerColor.blue); // yellow skipped
    s = s.forfeit(PlayerColor.blue);
    expect(s.isOver, isTrue);
    expect(s.winner, PlayerColor.red);
    expect(s.rankings, [PlayerColor.red, PlayerColor.blue, PlayerColor.yellow]);
  });
}
