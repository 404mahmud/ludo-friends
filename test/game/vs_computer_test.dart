import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/game/local_game_controller.dart';

int Function() dice(List<int> values) {
  var i = 0;
  return () => values[i++ % values.length];
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test('the computer takes its turns and hands the dice back', () async {
    final g = LocalGameController(
      playerCount: 2,
      bots: {PlayerColor.yellow},
      rollDice: dice([3, 6, 4, 2]),
      speed: 0,
    );
    expect(g.me, PlayerColor.red);
    expect(g.isMyTurn, isTrue);
    await g.roll(); // red 3: no moves. Yellow: 6, comes out, 4 moves it on.
    await settle();
    expect(g.state.currentPlayer, PlayerColor.red);
    expect(g.isMyTurn, isTrue);
    expect(g.state.tokens[PlayerColor.yellow]!.where((p) => p >= 0), [4]);
    g.dispose();
  });

  test('you cannot act on the computer\'s turn', () async {
    final g = LocalGameController(
      playerCount: 2,
      bots: {PlayerColor.yellow},
      rollDice: dice([3]),
      speed: 1,
    );
    final rolling = g.roll();
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    expect(g.state.currentPlayer, PlayerColor.yellow);
    expect(g.canRoll, isFalse);
    expect(g.nameOf(PlayerColor.yellow), 'Yellow (computer)');
    expect(g.nameOf(PlayerColor.red), 'You');
    g.dispose();
    await rolling;
  });

  test('a computer-only race plays to the end', () async {
    final g = LocalGameController(
      playerCount: 4,
      bots: {PlayerColor.green, PlayerColor.yellow, PlayerColor.blue},
      speed: 0,
    );
    // Red keeps rolling; everyone else is the computer.
    for (var i = 0; i < 3000 && !g.state.isOver; i++) {
      if (g.canRoll) {
        await g.roll();
      } else if (g.canMove) {
        await g.move(g.state.legalMoves().first);
      } else {
        await settle();
      }
    }
    expect(g.state.isOver, isTrue);
    expect(g.state.rankings.toSet().length, 4);
    g.dispose();
  });
}
