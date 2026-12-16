import 'dart:math';

import 'package:flutter/foundation.dart';

import '../engine/engine.dart';

typedef MovingToken = ({PlayerColor color, int index, int progress});

/// Moments worth a sound effect.
enum GameSound { roll, step, capture, home, finish, reaction }

/// Shared base for local and online games.
///
/// It owns the [GameState] shown on screen and knows how to *present* an
/// action: tumble the dice, hop a token square by square, show a notice.
/// Subclasses decide where actions come from (this phone, or the network).
abstract class GameController extends ChangeNotifier {
  GameController(this.state, {this.speed = 1.0}) {
    diceOwner = state.currentPlayer;
  }

  static final _rng = Random();
  static int randomRoll() => _rng.nextInt(6) + 1;

  /// Multiplier on every delay; 0 makes everything instant (tests).
  final double speed;

  GameState state;

  /// Whose panel shows the dice, and what it shows (null = not rolled yet).
  late PlayerColor diceOwner;
  int? diceValue;
  bool rolling = false;

  /// True while something is animating or being sent; input is ignored.
  bool busy = false;

  /// Short message about what just happened ("No moves possible", ...).
  String? notice;

  MovingToken? _moving;
  bool disposed = false;

  /// Bumped by [resync]; animations started before it stop quietly.
  int epoch = 0;
  bool _stale(int e) => disposed || e != epoch;

  /// Whether the person holding this phone may act for the current player.
  bool get isMyTurn;

  /// The colour of the person holding this phone, if there is exactly one
  /// (online, or playing the computer). Null for pass-and-play.
  PlayerColor? get me => null;

  /// Display name for a seat.
  String nameOf(PlayerColor c) => colorLabel(c);

  /// Name for tight spaces such as the corner panels.
  String shortNameOf(PlayerColor c) => nameOf(c);

  /// A word under the name in the panel, if any (e.g. Computer, Away).
  String? tagOf(PlayerColor c) => null;

  /// Headline for the end of the game.
  String winnerTitle() {
    final w = state.rankings.first;
    return w == me ? 'You win!' : '${nameOf(w)} wins!';
  }

  /// Called at moments worth a sound effect.
  void Function(GameSound sound)? onSound;
  void _sound(GameSound s) => onSound?.call(s);

  Future<void> roll();
  Future<void> move(int index);

  bool get canRoll => isMyTurn && !busy && state.phase == TurnPhase.roll;
  bool get canMove => isMyTurn && !busy && state.phase == TurnPhase.move;

  /// Token indices the current player may tap right now.
  Set<int> get movableTokens => canMove ? state.legalMoves().toSet() : const {};

  /// True when every legal move ends in the same place (e.g. all tokens in
  /// base on a 6), so there's no point asking the player to choose.
  bool get noRealChoice {
    if (state.phase != TurnPhase.move) return false;
    final mine = state.tokens[state.currentPlayer]!;
    return state.legalMoves().map((i) => mine[i]).toSet().length == 1;
  }

  /// Where to draw a token, including one that is mid-move.
  int displayProgress(PlayerColor c, int index) {
    final m = _moving;
    if (m != null && m.color == c && m.index == index) return m.progress;
    return state.tokens[c]![index];
  }

  bool isMoving(PlayerColor c, int index) => _moving?.color == c && _moving?.index == index;

  Future<void> present(GameAction action) => switch (action) {
        RollAction() => presentRoll(action),
        MoveAction() => presentMove(action),
        ForfeitAction() => presentForfeit(action),
      };

  Future<void> presentForfeit(ForfeitAction action) async {
    final next = state.apply(action);
    notice = '${nameOf(action.player)} left the game';
    _commit(next);
    notify();
  }

  Future<void> presentRoll(RollAction action) async {
    final e = epoch;
    rolling = true;
    notice = null;
    diceOwner = action.player;
    _sound(GameSound.roll);
    notify();
    await pause(450);
    if (_stale(e)) return;

    final next = state.apply(action);
    rolling = false;
    diceValue = action.value;
    if (next.phase == TurnPhase.move) {
      state = next;
      notify();
      return;
    }

    // The turn passed straight away: show why, then hand over the dice.
    notice = action.value == 6 && state.sixesInRow == 2
        ? 'Three 6s in a row: turn lost'
        : 'No moves possible';
    notify();
    await pause(1000);
    if (_stale(e)) return;
    notice = null;
    _commit(next);
    notify();
  }

  Future<void> presentMove(MoveAction action) async {
    final e = epoch;
    final player = action.player;
    final from = state.tokens[player]![action.tokenIndex];
    final to = Board.target(from, state.lastRoll!)!;
    final hops = from == Board.inBase ? [to] : [for (var p = from + 1; p <= to; p++) p];
    notice = null;

    for (final p in hops) {
      _moving = (color: player, index: action.tokenIndex, progress: p);
      _sound(GameSound.step);
      notify();
      await pause(140);
      if (_stale(e)) return;
    }

    final next = state.apply(action);
    _moving = null;
    if (_opponentsInBase(next, player) > _opponentsInBase(state, player)) {
      notice = '${nameOf(player)} captured a token!';
      _sound(GameSound.capture);
    } else if (next.rankings.contains(player) && !state.rankings.contains(player)) {
      notice = '${nameOf(player)} finished ${ordinal(next.rankings.indexOf(player))}!';
      _sound(GameSound.finish);
    } else if (to == Board.homeProgress) {
      notice = 'Token home!';
      _sound(GameSound.home);
    }
    _commit(next);
    notify();
  }

  /// Abandon any animation in progress and show [next] as it is, e.g. when
  /// the server turned down a move this phone had already started showing.
  void resync(GameState next) {
    epoch++;
    busy = false;
    jumpTo(next);
  }

  /// Jump straight to [next] without animating (e.g. rejoining a game).
  void jumpTo(GameState next) {
    _moving = null;
    rolling = false;
    diceValue = next.phase == TurnPhase.move ? next.lastRoll : null;
    state = next;
    diceOwner = next.currentPlayer;
    notify();
  }

  void _commit(GameState next) {
    if (next.currentPlayer != state.currentPlayer || next.isOver) diceValue = null;
    state = next;
    diceOwner = next.currentPlayer;
  }

  static int _opponentsInBase(GameState s, PlayerColor me) => s.tokens.entries
      .where((e) => e.key != me)
      .expand((e) => e.value)
      .where((p) => p == Board.inBase)
      .length;

  static String colorLabel(PlayerColor c) => '${c.name[0].toUpperCase()}${c.name.substring(1)}';
  static String ordinal(int i) => const ['1st', '2nd', '3rd', '4th'][i];

  Future<void> pause(int ms) => Future.delayed(Duration(milliseconds: (ms * speed).round()));

  void notify() {
    if (!disposed) notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
