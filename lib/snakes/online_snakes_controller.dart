import 'dart:async';

import '../engine/engine.dart';
import '../game/game_controller.dart';
import '../game/room_social.dart';
import '../l10n/strings.dart';
import '../online/room.dart';
import 'snakes_controller.dart';
import 'snakes_game.dart';

/// Snake Ludo across phones, working just like online Classic Ludo: each
/// phone rolls only for its own colour, every roll comes back through the
/// room and is animated in order, chat and stickers work the same, and if
/// someone goes quiet for [turnTimeout] the others roll for them.
class OnlineSnakesController extends SnakesGameController with RoomSocial {
  OnlineSnakesController({
    required this.backend,
    required Room room,
    int Function()? rollDice,
    this.turnTimeout = const Duration(seconds: 30),
    this.followUpDelay = const Duration(milliseconds: 1500),
    super.speed,
  })  : _room = room,
        myColor = room.colorOf(backend.uid),
        _rollDice = rollDice ?? GameController.randomRoll,
        super(SnakesState.replay(room.colors, room.actions)) {
    // Rejoining mid-game: jump to the current position without animating.
    _presented = room.actions.length;
    _shown.addAll(room.actions);
    _seenActions = room.actions.length;
    diceValue = state.lastMove?.roll;
    initSocial(room);
    _sub = backend.watch(room.code).listen(_onRoom, onError: _onError);
    _scheduleStandIn();
  }

  @override
  final RoomBackend backend;
  @override
  final PlayerColor? myColor;
  final int Function() _rollDice;

  /// How long a player has to roll before others roll for them.
  final Duration turnTimeout;

  /// Gap between rolls when rolling for someone who is away.
  final Duration followUpDelay;

  Room _room;
  @override
  Room get room => _room;

  late final StreamSubscription<Room> _sub;
  int _presented = 0;
  final List<GameAction> _shown = [];
  int _seenActions = 0;
  bool _draining = false;
  bool _sending = false;
  Timer? _standIn;

  /// When the current turn began, as seen by this phone.
  DateTime turnStartedAt = DateTime.now();

  /// Set when sending a roll fails or the connection drops.
  String? error;

  bool get _caughtUp => _presented == _room.actions.length;
  bool get _iAmPlaying => myColor != null && state.active.contains(myColor);

  @override
  PlayerColor? get me => myColor;

  @override
  bool get isMyTurn => myColor != null && !state.isOver && state.current == myColor && _caughtUp && !_sending;

  /// True if [c]'s most recent roll was made for them.
  bool isAway(PlayerColor c) {
    for (final a in _room.actions.reversed) {
      if (a.player == c && a is! ForfeitAction) return a.auto;
    }
    return false;
  }

  @override
  String nameOf(PlayerColor c) {
    final p = _room.playerAt(c);
    if (p == null) return GameController.colorLabel(c);
    return c == myColor ? tr.youTag(p.name) : p.name;
  }

  @override
  String shortNameOf(PlayerColor c) => _room.playerAt(c)?.name ?? GameController.colorLabel(c);

  @override
  String? tagOf(PlayerColor c) => state.forfeited.contains(c)
      ? tr.left
      : isAway(c)
          ? tr.away
          : c == myColor
              ? tr.you
              : null;

  @override
  Future<void> roll() async {
    if (!canRoll) return;
    await _send(RollAction(myColor!, _rollDice()));
  }

  /// Leave the game for good. The others carry on (if only one is left,
  /// they win).
  Future<void> forfeit() async {
    if (!_iAmPlaying || state.isOver) return;
    await _send(ForfeitAction(myColor!), from: SnakesState.replay(_room.colors, _room.actions));
  }

  Future<void> _send(GameAction action, {SnakesState? from}) async {
    final next = (from ?? state).apply(action); // also validates before sending
    _sending = true;
    error = null;
    notify();
    try {
      await backend.submit(
        _room.code,
        action,
        index: _room.actions.length,
        nextTurn: next.isOver ? null : next.current,
        finished: next.isOver,
      );
    } catch (e) {
      // A stand-in roll losing a race with another phone is expected; only
      // report failures of our own rolls.
      if (!action.auto) error = tr.couldNotSendMove;
    } finally {
      _sending = false;
      notify();
    }
  }

  void _onRoom(Room room) {
    _room = room;
    updateSocial(room);
    if (room.actions.length != _seenActions) {
      _seenActions = room.actions.length;
      turnStartedAt = DateTime.now();
    }
    if (_divergedFrom(room.actions)) {
      // A write we saw early was turned down and taken back.
      _presented = room.actions.length;
      _shown
        ..clear()
        ..addAll(room.actions);
      resync(SnakesState.replay(room.colors, room.actions));
    }
    notify();
    _drain();
  }

  bool _divergedFrom(List<GameAction> actions) {
    if (actions.length < _shown.length) return true;
    for (var i = 0; i < _shown.length; i++) {
      if (actions[i] != _shown[i]) return true;
    }
    return false;
  }

  void _onError(Object e) {
    error = tr.lostConnection;
    notify();
  }

  /// Animate every roll we haven't shown yet, one at a time.
  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    busy = true;
    notify();
    while (_presented < _room.actions.length) {
      final e = epoch;
      final action = _room.actions[_presented];
      _shown.add(action);
      await present(action);
      if (disposed) return;
      if (e != epoch) continue; // resynced meanwhile; _presented was reset
      _presented++;
      if (action.auto && notice == null) notice = tr.awayPlayingFor(nameOf(action.player));
    }
    _draining = false;
    busy = false;
    notify();
    _scheduleStandIn();
  }

  /// If someone else is taking too long, get ready to roll for them.
  void _scheduleStandIn() {
    _standIn?.cancel();
    if (disposed || state.isOver || !_iAmPlaying || state.current == myColor) return;

    final last = _room.actions.isEmpty ? null : _room.actions.last;
    final Duration wait;
    if (last != null && last.auto && last.player == state.current) {
      wait = followUpDelay; // already rolling for them (a six): keep going
    } else {
      // Phones take turns to step in, so they don't all try at once.
      final order = state.active;
      final gap = (order.indexOf(myColor!) - order.indexOf(state.current)) % order.length;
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
    final player = state.current;
    if (player == myColor) return;
    await _send(RollAction(player, _rollDice(), auto: true));
  }

  @override
  void dispose() {
    _standIn?.cancel();
    disposeSocial();
    _sub.cancel();
    super.dispose();
  }
}
