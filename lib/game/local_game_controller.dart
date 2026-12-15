import '../engine/engine.dart';
import 'game_controller.dart';

export 'game_controller.dart' show MovingToken;

/// Pass-and-play on one phone: whoever holds it plays the current colour.
class LocalGameController extends GameController {
  LocalGameController({
    required int playerCount,
    int Function()? rollDice,
    super.speed,
  })  : _rollDice = rollDice ?? GameController.randomRoll,
        super(GameState.newGame(playerCount: playerCount));

  final int Function() _rollDice;

  @override
  bool get isMyTurn => !state.isOver;

  @override
  Future<void> roll() async {
    if (!canRoll) return;
    busy = true;
    notify();
    await presentRoll(RollAction(state.currentPlayer, _rollDice()));
    if (disposed) return;
    if (noRealChoice) {
      await pause(300);
      if (disposed) return;
      await presentMove(MoveAction(state.currentPlayer, state.legalMoves().first));
      if (disposed) return;
    }
    busy = false;
    notify();
  }

  @override
  Future<void> move(int index) async {
    if (!movableTokens.contains(index)) return;
    busy = true;
    notify();
    await presentMove(MoveAction(state.currentPlayer, index));
    if (disposed) return;
    busy = false;
    notify();
  }
}
