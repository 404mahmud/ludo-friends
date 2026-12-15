import 'dart:async';

import '../engine/engine.dart';
import '../online/room.dart';
import 'game_controller.dart';

/// A game played across phones. Each phone only acts for its own colour;
/// every action (its own included) arrives back through [RoomBackend.watch]
/// and is animated in order, so all boards stay in step.
///
/// If the player whose turn it is doesn't act within [turnTimeout] (their
/// phone is off, or they walked away), the other phones play for them with
/// [Bot] so the game keeps moving. They can take over again at any time.
class OnlineGameController extends GameController {
  OnlineGameController({
    required this.backend,
    required Room room,
    int Function()? rollDice,
    this.turnTimeout = const Duration(seconds: 30),
    this.followUpDelay = const Duration(milliseconds: 1500),
    super.speed,
  })  : _room = room,
        myColor = room.colorOf(backend.uid),
        _rollDice = rollDice ?? GameController.randomRoll,
        super(GameState.replay(room.colors, room.actions)) {
    // Rejoining mid-game: jump to the current position without animating.
    _presented = room.actions.length;
    _seenActions = room.actions.length;
    if (state.phase == TurnPhase.move) diceValue = state.lastRoll;
    _sub = backend.watch(room.code).listen(_onRoom, onError: _onError);
    _scheduleStandIn();
  }

  final RoomBackend backend;
  final PlayerColor? myColor;
  final int Function() _rollDice;

  /// How long a player has to act before others play for them.
  final Duration turnTimeout;

  /// Gap between moves when playing for someone who is away.
  final Duration followUpDelay;

  Room _room;
  Room get room => _room;

  late final StreamSubscription<Room> _sub;
  int _presented = 0;
  int _seenActions = 0;
  bool _draining = false;
  bool _sending = false;
  Timer? _standIn;

  /// When the current turn (or step of it) began, as seen by this phone.
  DateTime turnStartedAt = DateTime.now();

  /// Set when sending an action fails.
  String? error;

  bool get _caughtUp => _presented == _room.actions.length;

  bool get _iAmPlaying => myColor != null && state.active.contains(myColor);

  @override
  bool get isMyTurn =>
      myColor != null && !state.isOver && state.currentPlayer == myColor && _caughtUp && !_sending;

  /// True if [c]'s most recent action was played for them.
  bool isAway(PlayerColor c) {
    for (final a in _room.actions.reversed) {
      if (a.player == c && a is! ForfeitAction) return a.auto;
    }
    return false;
  }

  bool isMe(PlayerColor c) => c == myColor;

  @override
  String nameOf(PlayerColor c) {
    final p = _room.playerAt(c);
    if (p == null) return GameController.colorLabel(c);
    return c == myColor ? '${p.name} (you)' : p.name;
  }

  /// Name without the "(you)" tag, for tight spaces.
  String shortNameOf(PlayerColor c) => _room.playerAt(c)?.name ?? GameController.colorLabel(c);

  @override
  Future<void> roll() async {
    if (!canRoll) return;
    await _send(RollAction(myColor!, _rollDice()));
  }

  @override
  Future<void> move(int index) async {
    if (!movableTokens.contains(index)) return;
    await _send(MoveAction(myColor!, index));
  }

  /// Leave the game for good. Others carry on without you (in a 2-player
  /// game, the other player wins).
  Future<void> forfeit() async {
    if (!_iAmPlaying || state.isOver) return;
    // Work from the server's history, in case an animation is still running.
    await _send(
      ForfeitAction(myColor!),
      from: GameState.replay(_room.colors, _room.actions),
    );
  }

  Future<void> _send(GameAction action, {GameState? from}) async {
    final next = (from ?? state).apply(action); // also validates before sending
    _sending = true;
    error = null;
    notify();
    try {
      await backend.submit(
        _room.code,
        action,
        index: _room.actions.length,
        nextTurn: next.isOver ? null : next.currentPlayer,
        finished: next.isOver,
      );
    } catch (e) {
      // A stand-in move losing a race with another phone is expected; only
      // report failures of our own moves.
      if (!action.auto) error = 'Could not send your move. Check your connection.';
    } finally {
      _sending = false;
      notify();
    }
  }

  void _onRoom(Room room) {
    _room = room;
    if (room.actions.length != _seenActions) {
      _seenActions = room.actions.length;
      turnStartedAt = DateTime.now();
    }
    if (room.actions.length < _presented) {
      // Firestore showed our move straight away, then the server rejected
      // it and took it back: return to the server's version of the game.
      _presented = room.actions.length;
      resync(GameState.replay(room.colors, room.actions));
    }
    notify();
    _drain();
  }

  void _onError(Object e) {
    error = 'Lost connection to the game';
    notify();
  }

  /// Animate every action we haven't shown yet, one at a time.
  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    busy = true;
    notify();
    while (_presented < _room.actions.length) {
      final e = epoch;
      final action = _room.actions[_presented];
      await present(action);
      if (disposed) return;
      if (e != epoch) continue; // resynced meanwhile; _presented was reset
      _presented++;
      if (action.auto && notice == null) notice = '${nameOf(action.player)} is away: playing for them';
    }
    _draining = false;
    busy = false;
    notify();
    await _autoMove();
    _scheduleStandIn();
  }

  Future<void> _autoMove() async {
    if (!canMove || !noRealChoice) return;
    await pause(300);
    if (disposed || !canMove || !noRealChoice) return;
    await move(state.legalMoves().first);
  }

  /// If someone else is taking too long, get ready to play for them.
  void _scheduleStandIn() {
    _standIn?.cancel();
    if (disposed || state.isOver || !_iAmPlaying || state.currentPlayer == myColor) return;

    final last = _room.actions.isEmpty ? null : _room.actions.last;
    final Duration wait;
    if (last != null && last.auto && last.player == state.currentPlayer) {
      wait = followUpDelay; // already playing for them: keep going briskly
    } else {
      // Phones take turns to step in, so they don't all try at once.
      final order = state.active;
      final gap = (order.indexOf(myColor!) - order.indexOf(state.currentPlayer)) % order.length;
      final due = turnStartedAt.add(turnTimeout + Duration(seconds: 2 * (gap - 1)));
      final left = due.difference(DateTime.now());
      wait = left.isNegative ? Duration.zero : left;
    }
    final expected = _room.actions.length;
    _standIn = Timer(wait, () => _standInFor(expected));
  }

  Future<void> _standInFor(int expectedActions) async {
    if (disposed || _draining || _sending || !_caughtUp) return;
    if (_room.actions.length != expectedActions || state.isOver) return;
    final player = state.currentPlayer;
    if (player == myColor) return;
    final action = state.phase == TurnPhase.roll
        ? RollAction(player, _rollDice(), auto: true)
        : MoveAction(player, Bot.chooseMove(state), auto: true);
    await _send(action);
  }

  @override
  void dispose() {
    _standIn?.cancel();
    _sub.cancel();
    super.dispose();
  }
}
