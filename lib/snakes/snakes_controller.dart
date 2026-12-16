import 'package:flutter/foundation.dart';

import '../engine/engine.dart';
import '../game/game_controller.dart';
import '../l10n/strings.dart';
import 'snakes_game.dart';

/// Where to draw a token: on a square, or part-way ([t] 0..1) up the ladder
/// or down the snake that starts at [via].
typedef SnakesSpot = ({int square, int? via, double t});

/// Shared base for Snake Ludo on one phone and online. Owns the state shown
/// on screen and knows how to *present* a roll: tumble the dice, hop the
/// token, climb or slide. Subclasses decide where rolls come from.
abstract class SnakesGameController extends ChangeNotifier {
  SnakesGameController(this.state, {this.speed = 1.0});

  /// Multiplier on every delay; 0 makes everything instant (tests).
  final double speed;

  SnakesState state;
  int? diceValue;
  bool rolling = false;
  bool busy = false;
  String? notice;
  bool disposed = false;

  /// Bumped by [resync]; animations started before it stop quietly.
  int epoch = 0;
  bool _stale(int e) => disposed || e != epoch;

  /// Called at moments worth a sound effect.
  void Function(GameSound sound)? onSound;

  final Map<PlayerColor, SnakesSpot> _anim = {};

  /// The person holding this phone, if there is exactly one.
  PlayerColor? get me;

  bool get isMyTurn;
  bool get canRoll => isMyTurn && !busy;

  String nameOf(PlayerColor c);
  String shortNameOf(PlayerColor c);

  /// A word under the name, if any (e.g. Away, You).
  String? tagOf(PlayerColor c) => null;

  String winnerTitle() => state.winner == me ? tr.youWin : tr.wins(nameOf(state.winner!));

  SnakesSpot spotOf(PlayerColor c) => _anim[c] ?? (square: state.positions[c]!, via: null, t: 0);

  bool isMoving(PlayerColor c) => _anim.containsKey(c);

  Future<void> roll();

  Future<void> present(GameAction action) => switch (action) {
        RollAction() => presentRoll(action),
        ForfeitAction() => presentForfeit(action),
        MoveAction() => Future.value(),
      };

  Future<void> presentForfeit(ForfeitAction action) async {
    state = state.apply(action);
    notice = tr.leftGame(nameOf(action.player));
    notify();
  }

  /// Show [action]'s roll and everything it leads to.
  Future<void> presentRoll(RollAction action) async {
    final e = epoch;
    final p = action.player;
    rolling = true;
    notice = null;
    diceValue = null;
    onSound?.call(GameSound.roll);
    notify();
    await pause(500);
    if (_stale(e)) return;
    final next = state.apply(action);
    final m = next.lastMove!;
    rolling = false;
    diceValue = m.roll;
    notify();
    await pause(250);
    if (_stale(e)) return;

    if (m.kind == SnakesMoveKind.needOne) {
      notice = tr.needOneToStart(nameOf(p));
      notify();
      await pause(1200);
      if (_stale(e)) return;
      notice = null; // then show whose turn it is
    } else if (m.kind == SnakesMoveKind.bounce) {
      notice = tr.needExact(SnakesBoard.last - m.from);
      notify();
      await pause(1200);
      if (_stale(e)) return;
      notice = null;
    } else {
      for (var sq = m.from + 1; sq <= m.landed; sq++) {
        _anim[p] = (square: sq, via: null, t: 0);
        onSound?.call(GameSound.step);
        notify();
        await pause(170);
        if (_stale(e)) return;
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
          if (_stale(e)) return;
        }
      }
    }
    _anim.remove(p);
    state = next;
    if (next.isOver) {
      notice = null;
      onSound?.call(GameSound.finish);
    }
    notify();
    if (m.to != m.landed || notice != null) {
      await pause(500);
      if (_stale(e)) return;
    }
  }

  /// Abandon any animation and show [next] as it is.
  void resync(SnakesState next) {
    epoch++;
    _anim.clear();
    rolling = false;
    busy = false;
    diceValue = null;
    state = next;
    notify();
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

/// Snake Ludo on this phone: pass-and-play, or against the computer.
class SnakesController extends SnakesGameController {
  SnakesController({
    required int playerCount,
    this.bots = const {},
    int Function()? rollDice,
    super.speed,
  })  : _rollDice = rollDice ?? GameController.randomRoll,
        super(SnakesState.newGame(playerCount: playerCount)) {
    if (bots.contains(state.current)) _playBots();
  }

  final Set<PlayerColor> bots;
  final int Function() _rollDice;

  @override
  PlayerColor? get me {
    if (bots.isEmpty) return null;
    final humans = state.players.where((p) => !bots.contains(p)).toList();
    return humans.length == 1 ? humans.single : null;
  }

  @override
  bool get isMyTurn => !state.isOver && !bots.contains(state.current);

  @override
  String nameOf(PlayerColor c) {
    if (bots.contains(c)) return tr.computerName(c);
    if (c == me) return tr.you;
    return GameController.colorLabel(c);
  }

  @override
  String shortNameOf(PlayerColor c) => c == me ? tr.you : GameController.colorLabel(c);

  @override
  Future<void> roll() async {
    if (!canRoll) return;
    busy = true;
    await presentRoll(RollAction(state.current, _rollDice()));
    if (disposed) return;
    await _playBots();
  }

  Future<void> _playBots() async {
    busy = true;
    notify();
    while (!disposed && !state.isOver && bots.contains(state.current)) {
      await pause(650);
      if (disposed) return;
      await presentRoll(RollAction(state.current, _rollDice()));
    }
    if (disposed) return;
    busy = false;
    notify();
  }
}

double _easeInOut(double t) => t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t);
