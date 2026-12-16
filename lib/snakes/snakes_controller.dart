import 'package:flutter/foundation.dart';

import '../engine/engine.dart';
import '../game/game_controller.dart';
import '../l10n/strings.dart';
import 'snakes_game.dart';

/// Where to draw a token: on a square, or part-way ([t] 0..1) up the ladder
/// or down the snake that starts at [via].
typedef SnakesSpot = ({int square, int? via, double t});

/// Runs a Snake Ludo game on this phone (pass-and-play, or against the
/// computer) and presents each roll: tumbling dice, hops, climbs, bites.
class SnakesController extends ChangeNotifier {
  SnakesController({
    required int playerCount,
    this.bots = const {},
    int Function()? rollDice,
    this.speed = 1.0,
  })  : _rollDice = rollDice ?? GameController.randomRoll,
        state = SnakesState.newGame(playerCount: playerCount) {
    if (bots.contains(state.current)) _playBots();
  }

  final Set<PlayerColor> bots;
  final int Function() _rollDice;

  /// Multiplier on every delay; 0 makes everything instant (tests).
  final double speed;

  SnakesState state;
  int? diceValue;
  bool rolling = false;
  bool busy = false;
  String? notice;
  bool disposed = false;

  /// Called at moments worth a sound effect.
  void Function(GameSound sound)? onSound;

  final Map<PlayerColor, SnakesSpot> _anim = {};

  PlayerColor? get me {
    if (bots.isEmpty) return null;
    final humans = state.players.where((p) => !bots.contains(p)).toList();
    return humans.length == 1 ? humans.single : null;
  }

  bool get isMyTurn => !state.isOver && !bots.contains(state.current);
  bool get canRoll => isMyTurn && !busy;

  String nameOf(PlayerColor c) {
    if (bots.contains(c)) return tr.computerName(c);
    if (c == me) return tr.you;
    return GameController.colorLabel(c);
  }

  String shortNameOf(PlayerColor c) => c == me ? tr.you : GameController.colorLabel(c);

  String winnerTitle() => state.winner == me ? tr.youWin : tr.wins(nameOf(state.winner!));

  SnakesSpot spotOf(PlayerColor c) => _anim[c] ?? (square: state.positions[c]!, via: null, t: 0);

  bool isMoving(PlayerColor c) => _anim.containsKey(c);

  Future<void> roll() async {
    if (!canRoll) return;
    busy = true;
    await _turn();
    if (disposed) return;
    await _playBots();
  }

  Future<void> _playBots() async {
    busy = true;
    notify();
    while (!disposed && !state.isOver && bots.contains(state.current)) {
      await pause(650);
      if (disposed) return;
      await _turn();
    }
    if (disposed) return;
    busy = false;
    notify();
  }

  /// Roll for the current player and show what happens.
  Future<void> _turn() async {
    final p = state.current;
    rolling = true;
    notice = null;
    diceValue = null;
    onSound?.call(GameSound.roll);
    notify();
    await pause(500);
    if (disposed) return;
    final next = state.roll(_rollDice());
    final m = next.lastMove!;
    rolling = false;
    diceValue = m.roll;
    notify();
    await pause(250);
    if (disposed) return;

    if (m.kind == SnakesMoveKind.bounce) {
      notice = tr.needExact(SnakesBoard.last - m.from);
      notify();
      await pause(900);
    } else {
      for (var sq = m.from + 1; sq <= m.landed; sq++) {
        _anim[p] = (square: sq, via: null, t: 0);
        onSound?.call(GameSound.step);
        notify();
        await pause(170);
        if (disposed) return;
      }
      if (m.to != m.landed) {
        final up = m.to > m.landed;
        notice = up ? tr.climbed(nameOf(p)) : tr.bitten(nameOf(p));
        onSound?.call(up ? GameSound.home : GameSound.capture);
        final frames = up ? 22 : 34;
        for (var i = 1; i <= frames; i++) {
          _anim[p] = (square: m.landed, via: m.landed, t: _easeInOut(i / frames));
          notify();
          await pause(28);
          if (disposed) return;
        }
      }
    }
    _anim.remove(p);
    state = next;
    if (next.isOver) {
      notice = null;
      onSound?.call(GameSound.finish);
    } else if (next.current == p && m.roll == 6) {
      notice ??= tr.rollAgain;
    }
    notify();
    if (m.to != m.landed || notice != null) {
      await pause(500);
      if (disposed) return;
    }
  }

  Future<void> pause(int ms) => speed == 0
      ? Future<void>.value()
      : Future<void>.delayed(Duration(milliseconds: (ms * speed).round()));

  void notify() {
    if (!disposed) notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

double _easeInOut(double t) => t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t);
