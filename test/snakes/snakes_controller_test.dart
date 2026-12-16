import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/snakes/snakes_controller.dart';
import 'package:ludo_friends/snakes/snakes_game.dart';

void main() {
  test('the computer plays a whole game against itself to a winner', () async {
    final g = SnakesController(
      playerCount: 3,
      bots: {PlayerColor.red, PlayerColor.yellow, PlayerColor.blue},
      speed: 0,
    );
    for (var i = 0; i < 5000 && !g.state.isOver; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(g.state.isOver, isTrue);
    expect(g.state.positions[g.state.winner], SnakesBoard.last);
    expect(g.state.rankings.toSet(), g.state.players.toSet());
  });

  test('your roll moves you, then the computer takes its turn', () async {
    final rolls = [1, 3];
    final g = SnakesController(playerCount: 2, bots: {PlayerColor.yellow}, rollDice: () => rolls.removeAt(0), speed: 0);
    expect(g.me, PlayerColor.red);
    expect(g.canRoll, isTrue);
    await g.roll();
    expect(g.state.positions[PlayerColor.red], 1);
    expect(g.state.positions[PlayerColor.yellow], 0, reason: 'a 3 is not enough to start');
    expect(g.state.current, PlayerColor.red);
  });
}
