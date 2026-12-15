import 'dart:async';

import '../engine/engine.dart';
import '../online/room.dart';
import 'game_controller.dart';

/// A game played across phones. Each phone only acts for its own colour;
/// every action (its own included) arrives back through [RoomBackend.watch]
/// and is animated in order, so all boards stay in step.
class OnlineGameController extends GameController {
  OnlineGameController({
    required this.backend,
    required Room room,
    int Function()? rollDice,
    super.speed,
  })  : _room = room,
        myColor = room.colorOf(backend.uid),
        _rollDice = rollDice ?? GameController.randomRoll,
        super(GameState.replay(room.colors, room.actions)) {
    // Rejoining mid-game: jump to the current position without animating.
    _presented = room.actions.length;
    if (state.phase == TurnPhase.move) diceValue = state.lastRoll;
    _sub = backend.watch(room.code).listen(_onRoom, onError: _onError);
  }

  final RoomBackend backend;
  final PlayerColor? myColor;
  final int Function() _rollDice;

  Room _room;
  Room get room => _room;

  late final StreamSubscription<Room> _sub;
  int _presented = 0;
  bool _draining = false;
  bool _sending = false;

  /// Set when sending an action fails.
  String? error;

  bool get _caughtUp => _presented == _room.actions.length;

  @override
  bool get isMyTurn =>
      myColor != null && !state.isOver && state.currentPlayer == myColor && _caughtUp && !_sending;

  @override
  String nameOf(PlayerColor c) {
    final p = _room.playerAt(c);
    if (p == null) return GameController.colorLabel(c);
    return c == myColor ? '${p.name} (you)' : p.name;
  }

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

  Future<void> _send(GameAction action) async {
    final next = state.apply(action); // also validates before sending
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
      error = 'Could not send your move. Check your connection.';
    } finally {
      _sending = false;
      notify();
    }
  }

  void _onRoom(Room room) {
    _room = room;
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
      await present(_room.actions[_presented]);
      if (disposed) return;
      if (e != epoch) continue; // resynced meanwhile; _presented was reset
      _presented++;
    }
    _draining = false;
    busy = false;
    notify();
    await _autoMove();
  }

  Future<void> _autoMove() async {
    if (!canMove || !noRealChoice) return;
    await pause(300);
    if (disposed || !canMove || !noRealChoice) return;
    await move(state.legalMoves().first);
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
