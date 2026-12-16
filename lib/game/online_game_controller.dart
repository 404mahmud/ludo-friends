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
    _shown.addAll(room.actions);
    _seenActions = room.actions.length;
    if (state.phase == TurnPhase.move) diceValue = state.lastRoll;
    room.reactions.forEach((uid, r) => _seenReactions[uid] = r.n); // don't replay old ones
    _myReactions = room.reactions[backend.uid]?.n ?? 0;
    _chatKnown = room.chat.length;
    _chatRead = room.chat.length;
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

  /// Actions on screen, including one still animating.
  final List<GameAction> _shown = [];
  int _seenActions = 0;
  bool _draining = false;
  bool _sending = false;
  Timer? _standIn;

  /// When the current turn (or step of it) began, as seen by this phone.
  DateTime turnStartedAt = DateTime.now();

  /// Emoji currently floating over each player's panel.
  final Map<PlayerColor, Reaction> bubbles = {};
  final Map<String, int> _seenReactions = {};
  final Map<PlayerColor, Timer> _bubbleTimers = {};
  int _myReactions = 0;
  DateTime _lastReaction = DateTime(2000);

  /// How long a reaction stays on screen.
  static const bubbleTime = Duration(milliseconds: 2500);

  /// The sticker popping out of the middle of the board, if any. [key]
  /// changes with every new sticker so the animation restarts.
  ({PlayerColor from, Reaction reaction, int key})? popup;
  int _popupKey = 0;
  Timer? _popupTimer;

  // ---- Chat ----

  int _chatKnown = 0;
  int _chatRead = 0;
  Timer? _toastTimer;

  /// True while the chat sheet is open: new messages count as read.
  bool chatOpen = false;

  /// The newest message from someone else, shown briefly over the board.
  ChatMessage? chatToast;

  List<ChatMessage> get chat => _room.chat;

  /// Messages from others that arrived since the chat was last open.
  int get unreadChat =>
      [for (var i = _chatRead; i < chat.length; i++) chat[i]].where((m) => m.uid != backend.uid).length;

  void markChatRead() {
    _chatRead = chat.length;
    notify();
  }

  /// Display name for the sender of a chat message.
  String senderName(ChatMessage m) {
    final c = _room.colorOf(m.uid);
    if (m.uid == backend.uid) return 'You';
    return c == null ? 'Player' : shortNameOf(c);
  }

  PlayerColor? senderColor(ChatMessage m) => _room.colorOf(m.uid);

  /// Send a chat message. Returns false if it couldn't be sent.
  Future<bool> sendChat(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || myColor == null) return false;
    final message = clean.length > ChatMessage.maxLength ? clean.substring(0, ChatMessage.maxLength) : clean;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        // Numbered by position; if someone else wrote at the same moment the
        // server turns ours down and we try again with the next number.
        await backend.sendChat(_room.code, message, _room.chat.length);
        return true;
      } catch (_) {
        await Future<void>.delayed(Duration(milliseconds: 250 * (attempt + 1)));
        if (disposed) return false;
      }
    }
    return false;
  }

  void _checkChat(Room room) {
    if (room.chat.length <= _chatKnown) return;
    final fresh = room.chat.sublist(_chatKnown);
    _chatKnown = room.chat.length;
    if (chatOpen) {
      _chatRead = room.chat.length;
      return;
    }
    final others = fresh.where((m) => m.uid != backend.uid);
    if (others.isEmpty) return;
    chatToast = others.last;
    onSound?.call(GameSound.reaction);
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(seconds: 4), () {
      chatToast = null;
      notify();
    });
  }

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
  PlayerColor? get me => myColor;

  @override
  String nameOf(PlayerColor c) {
    final p = _room.playerAt(c);
    if (p == null) return GameController.colorLabel(c);
    return c == myColor ? '${p.name} (you)' : p.name;
  }

  /// Name without the "(you)" tag, for tight spaces.
  @override
  String? tagOf(PlayerColor c) => isAway(c) ? 'Away' : isMe(c) ? 'You' : null;

  @override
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

  /// Send an emoji to everyone. Ignored if sent too quickly after the last.
  Future<void> react(String emoji) async {
    if (myColor == null) return;
    final now = DateTime.now();
    if (now.difference(_lastReaction) < const Duration(milliseconds: 800)) return;
    _lastReaction = now;
    final n = ++_myReactions;
    _seenReactions[backend.uid] = n;
    _showBubble(myColor!, (emoji: emoji, n: n));
    try {
      await backend.react(_room.code, emoji, n);
    } catch (_) {
      // Reactions are just for fun; a lost one doesn't matter.
    }
  }

  void _showBubble(PlayerColor c, Reaction r) {
    bubbles[c] = r;
    popup = (from: c, reaction: r, key: ++_popupKey);
    _popupTimer?.cancel();
    _popupTimer = Timer(bubbleTime, () {
      popup = null;
      notify();
    });
    onSound?.call(GameSound.reaction);
    _bubbleTimers[c]?.cancel();
    _bubbleTimers[c] = Timer(bubbleTime, () {
      bubbles.remove(c);
      notify();
    });
    notify();
  }

  void _checkReactions(Room room) {
    room.reactions.forEach((uid, r) {
      if (_seenReactions[uid] == r.n) return;
      _seenReactions[uid] = r.n;
      final c = room.colorOf(uid);
      if (c != null) _showBubble(c, r);
    });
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
    _checkReactions(room);
    _checkChat(room);
    if (room.actions.length != _seenActions) {
      _seenActions = room.actions.length;
      turnStartedAt = DateTime.now();
    }
    if (_divergedFrom(room.actions)) {
      // Firestore showed our move straight away, then the server rejected
      // it and took it back: return to the server's version of the game.
      _presented = room.actions.length;
      _shown
        ..clear()
        ..addAll(room.actions);
      resync(GameState.replay(room.colors, room.actions));
    }
    notify();
    _drain();
  }

  /// True if something we showed (or are showing) is not in the server's
  /// history: a write we saw early was turned down and taken back.
  bool _divergedFrom(List<GameAction> actions) {
    if (actions.length < _shown.length) return true;
    for (var i = 0; i < _shown.length; i++) {
      if (actions[i] != _shown[i]) return true;
    }
    return false;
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
      _shown.add(action);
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
    _popupTimer?.cancel();
    _toastTimer?.cancel();
    for (final t in _bubbleTimers.values) {
      t.cancel();
    }
    _sub.cancel();
    super.dispose();
  }
}
