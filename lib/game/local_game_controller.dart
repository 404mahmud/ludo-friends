import '../engine/engine.dart';
import 'game_controller.dart';
import '../l10n/strings.dart';

export 'game_controller.dart' show MovingToken;

/// A game on one phone: pass-and-play, or against the computer. Seats in
/// [bots] are played by [Bot]; every other seat by whoever holds the phone.
class LocalGameController extends GameController {
  LocalGameController({
    required int playerCount,
    this.bots = const {},
    int Function()? rollDice,
    super.speed,
  })  : _rollDice = rollDice ?? GameController.randomRoll,
        super(GameState.newGame(playerCount: playerCount)) {
    if (bots.contains(state.currentPlayer)) _playBots();
  }

  /// Seats the computer plays.
  final Set<PlayerColor> bots;
  final int Function() _rollDice;

  bool get vsComputer => bots.isNotEmpty;

  @override
  PlayerColor? get me {
    if (!vsComputer) return null;
    final humans = state.players.where((p) => !bots.contains(p)).toList();
    return humans.length == 1 ? humans.single : null;
  }

  @override
  bool get isMyTurn => !state.isOver && !bots.contains(state.currentPlayer);

  @override
  String nameOf(PlayerColor c) {
    if (bots.contains(c)) return tr.computerName(c);
    if (c == me) return tr.you;
    return GameController.colorLabel(c);
  }

  @override
  String shortNameOf(PlayerColor c) => c == me ? tr.you : GameController.colorLabel(c);

  @override
  String? tagOf(PlayerColor c) => bots.contains(c) ? tr.computer : null;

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
    await _playBots();
  }

  @override
  Future<void> move(int index) async {
    if (!movableTokens.contains(index)) return;
    busy = true;
    notify();
    await presentMove(MoveAction(state.currentPlayer, index));
    if (disposed) return;
    await _playBots();
  }

  /// Let the computer take every turn up to the next human one.
  Future<void> _playBots() async {
    busy = true;
    notify();
    while (!disposed && !state.isOver && bots.contains(state.currentPlayer)) {
      final p = state.currentPlayer;
      if (state.phase == TurnPhase.roll) {
        await pause(600);
        if (disposed) return;
        await presentRoll(RollAction(p, _rollDice()));
      } else {
        await pause(400);
        if (disposed) return;
        await presentMove(MoveAction(p, Bot.chooseMove(state)));
      }
    }
    if (disposed) return;
    busy = false;
    notify();
  }
}
