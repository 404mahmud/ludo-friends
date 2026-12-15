import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/game/local_game_controller.dart';

/// A controller whose dice come up [rolls] in order, with no delays.
LocalGameController rigged(List<int> rolls, {int players = 2}) {
  final it = rolls.iterator;
  return LocalGameController(
    playerCount: players,
    speed: 0,
    rollDice: () => (it..moveNext()).current,
  );
}

void main() {
  test('a non-6 at the start passes the dice to the next player', () async {
    final g = rigged([3]);
    await g.roll();
    expect(g.state.currentPlayer, PlayerColor.yellow);
    expect(g.diceOwner, PlayerColor.yellow);
    expect(g.diceValue, isNull);
    expect(g.busy, isFalse);
    expect(g.notice, isNull, reason: 'stale "No moves" must not show on the next turn');
  });

  test('a 6 with everyone in base moves a token out automatically', () async {
    final g = rigged([6]);
    await g.roll();
    expect(g.state.tokens[PlayerColor.red], [0, -1, -1, -1]);
    expect(g.state.currentPlayer, PlayerColor.red);
    expect(g.canRoll, isTrue);
  });

  test('the only movable token is moved automatically', () async {
    final g = rigged([6, 4]);
    await g.roll();
    await g.roll();
    expect(g.state.tokens[PlayerColor.red], [4, -1, -1, -1]);
    expect(g.state.currentPlayer, PlayerColor.yellow);
  });

  test('with a real choice the player picks the token', () async {
    final g = rigged([6, 6, 2]);
    await g.roll(); // token 0 out
    await g.roll(); // a 6 again: move token 0 on, or bring another out
    expect(g.canMove, isTrue);
    expect(g.movableTokens, {0, 1, 2, 3});
    await g.move(1);
    expect(g.state.tokens[PlayerColor.red], [0, 0, -1, -1]);
    await g.roll(); // a 2: both tokens on square 0, so no real choice
    expect(g.state.tokens[PlayerColor.red], [2, 0, -1, -1]);
  });

  test('taps on tokens that cannot move are ignored', () async {
    final g = rigged([6, 6]);
    await g.roll();
    await g.roll();
    await g.move(7);
    expect(g.canMove, isTrue);
  });
}
