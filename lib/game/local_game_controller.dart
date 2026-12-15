import 'dart:math';

import 'package:flutter/foundation.dart';

import '../engine/engine.dart';

typedef MovingToken = ({PlayerColor color, int index, int progress});

/// Runs a pass-and-play game on one phone: rolls the dice, applies actions to
/// the engine, and paces things (dice tumble, hop-by-hop token movement) so
/// the UI can animate them.
class LocalGameController extends ChangeNotifier {
  LocalGameController({
    required int playerCount,
    int Function()? rollDice,
    this.speed = 1.0,
  })  : state = GameState.newGame(playerCount: playerCount),
        _rollDice = rollDice ?? _randomRoll {
    diceOwner = state.currentPlayer;
  }

  static final _rng = Random();
  static int _randomRoll() => _rng.nextInt(6) + 1;

  final int Function() _rollDice;

  /// Multiplier on every delay; 0 makes the game run instantly (tests).
  final double speed;

  GameState state;

  /// Whose panel shows the dice, and what it shows (null = not rolled yet).
  late PlayerColor diceOwner;
  int? diceValue;
  bool rolling = false;

  /// True while something is animating; input is ignored meanwhile.
  bool busy = false;

  /// Short message about what just happened ("No moves possible", ...).
  String? notice;

  MovingToken? _moving;
  bool _disposed = false;

  bool get canRoll => !busy && state.phase == TurnPhase.roll;
  bool get canMove => !busy && state.phase == TurnPhase.move;

  /// Token indices the current player may tap right now.
  Set<int> get movableTokens => canMove ? state.legalMoves().toSet() : const {};

  /// Where to draw a token, including one that is mid-move.
  int displayProgress(PlayerColor c, int index) {
    final m = _moving;
    if (m != null && m.color == c && m.index == index) return m.progress;
    return state.tokens[c]![index];
  }

  bool isMoving(PlayerColor c, int index) => _moving?.color == c && _moving?.index == index;

  Future<void> roll() async {
    if (!canRoll) return;
    final player = state.currentPlayer;
    busy = true;
    rolling = true;
    notice = null;
    diceOwner = player;
    _notify();

    await _pause(450);
    if (_disposed) return;

    final value = _rollDice();
    final next = state.apply(RollAction(player, value));
    rolling = false;
    diceValue = value;

    if (next.phase == TurnPhase.move) {
      state = next;
      _notify();
      // If every legal move ends up the same (e.g. all tokens in base on a 6),
      // there's no real choice: move automatically.
      final moves = next.legalMoves();
      if (moves.map((i) => next.tokens[player]![i]).toSet().length == 1) {
        await _pause(300);
        if (_disposed) return;
        await _animateMove(moves.first);
        if (_disposed) return;
      }
      busy = false;
      _notify();
      return;
    }

    // The turn passed straight away: show why, then hand over the dice.
    notice = value == 6 && state.sixesInRow == 2
        ? 'Three 6s in a row: turn lost'
        : 'No moves possible';
    _notify();
    await _pause(1000);
    if (_disposed) return;
    notice = null;
    _commit(next);
    busy = false;
    _notify();
  }

  Future<void> move(int index) async {
    if (!movableTokens.contains(index)) return;
    busy = true;
    notice = null;
    _notify();
    await _animateMove(index);
    if (_disposed) return;
    busy = false;
    _notify();
  }

  Future<void> _animateMove(int index) async {
    final player = state.currentPlayer;
    final from = state.tokens[player]![index];
    final to = Board.target(from, state.lastRoll!)!;
    final hops = from == Board.inBase ? [to] : [for (var p = from + 1; p <= to; p++) p];

    for (final p in hops) {
      _moving = (color: player, index: index, progress: p);
      _notify();
      await _pause(140);
      if (_disposed) return;
    }

    final next = state.apply(MoveAction(player, index));
    _moving = null;
    if (_opponentsInBase(next, player) > _opponentsInBase(state, player)) {
      notice = '${_label(player)} captured a token!';
    } else if (next.rankings.contains(player) && !state.rankings.contains(player)) {
      notice = '${_label(player)} finished ${_ordinal(next.rankings.indexOf(player))}!';
    } else if (to == Board.homeProgress) {
      notice = 'Token home!';
    }
    _commit(next);
  }

  void _commit(GameState next) {
    if (next.currentPlayer != state.currentPlayer || next.isOver) {
      diceValue = null;
    }
    state = next;
    diceOwner = next.currentPlayer;
  }

  static int _opponentsInBase(GameState s, PlayerColor me) => s.tokens.entries
      .where((e) => e.key != me)
      .expand((e) => e.value)
      .where((p) => p == Board.inBase)
      .length;

  static String _label(PlayerColor c) => '${c.name[0].toUpperCase()}${c.name.substring(1)}';
  static String _ordinal(int i) => const ['1st', '2nd', '3rd', '4th'][i];

  Future<void> _pause(int ms) => Future.delayed(Duration(milliseconds: (ms * speed).round()));

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
