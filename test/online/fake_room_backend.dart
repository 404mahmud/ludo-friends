import 'dart:async';

import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/online/room.dart';

/// In-memory stand-in for Firestore, shared by several fake phones. It also
/// enforces what the security rules enforce, so tests catch bad writes.
class FakeServer {
  final rooms = <String, Room>{};
  final _changes = StreamController<Room>.broadcast();
  var _nextCode = 0;

  /// Make the next action write behave like a rules rejection in Firestore:
  /// the change shows up locally first, then is rolled back and fails.
  bool rejectNextSubmit = false;

  RoomBackend phone(String uid) => _FakeBackend(this, uid);

  void _put(Room room) {
    rooms[room.code] = room;
    _changes.add(room);
  }

  Room _get(String code) => rooms[code] ?? (throw RoomException('No game found with code $code'));

  Room _copy(
    Room r, {
    RoomStatus? status,
    Map<String, RoomPlayer>? players,
    List<PlayerColor>? colors,
    List<GameAction>? actions,
    PlayerColor? turn,
    bool clearTurn = false,
    Map<String, Reaction>? reactions,
    List<ChatMessage>? chat,
  }) =>
      Room(
        code: r.code,
        hostUid: r.hostUid,
        status: status ?? r.status,
        maxPlayers: r.maxPlayers,
        game: r.game,
        players: players ?? r.players,
        colors: colors ?? r.colors,
        actions: actions ?? r.actions,
        turn: clearTurn ? null : (turn ?? r.turn),
        reactions: reactions ?? r.reactions,
        chat: chat ?? r.chat,
      );
}

class _FakeBackend implements RoomBackend {
  _FakeBackend(this.server, this.uid);

  final FakeServer server;

  @override
  final String uid;

  @override
  Future<void> signIn() async {}

  @override
  Future<void> sendChat(String code, String text, int n) async {
    final room = server._get(code);
    // Mirrors the security rules.
    if (!room.players.containsKey(uid)) throw StateError('not in this room');
    if (n != room.chat.length) throw StateError('stale chat index');
    if (text.isEmpty || text.length > ChatMessage.maxLength) throw StateError('bad message');
    server._put(server._copy(room, chat: [...room.chat, ChatMessage(uid: uid, text: text, n: n)]));
  }

  @override
  Future<void> react(String code, String emoji, int n) async {
    final room = server._get(code);
    if (!room.players.containsKey(uid)) throw StateError('not in this room');
    server._put(server._copy(room, reactions: {...room.reactions, uid: (emoji: emoji, n: n)}));
  }

  @override
  Future<String> createRoom({required int maxPlayers, required String name, GameKind game = GameKind.classic}) async {
    final code = 'ROOM${server._nextCode++}'.padRight(6, 'X');
    server._put(Room(
      code: code,
      hostUid: uid,
      status: RoomStatus.lobby,
      maxPlayers: maxPlayers,
      game: game,
      players: {uid: RoomPlayer(uid: uid, name: name, color: Room.seatOrder(maxPlayers).first)},
    ));
    return code;
  }

  @override
  Future<Room> joinRoom(String code, {required String name}) async {
    final room = server._get(code);
    if (room.players.containsKey(uid)) return room;
    if (room.status != RoomStatus.lobby) throw RoomException('That game has already started');
    final color = room.nextFreeColor ?? (throw RoomException('That game is full'));
    final joined = server._copy(room, players: {
      ...room.players,
      uid: RoomPlayer(uid: uid, name: name, color: color),
    });
    server._put(joined);
    return joined;
  }

  @override
  Future<void> startGame(String code) async {
    final room = server._get(code);
    if (room.hostUid != uid) throw RoomException('Only the host can start the game');
    if (!room.canStart) throw RoomException('Waiting for more players');
    final colors = room.seated.map((p) => p.color).toList();
    server._put(server._copy(room, status: RoomStatus.playing, colors: colors, turn: colors.first));
  }

  @override
  Stream<Room> watch(String code) async* {
    yield server._get(code);
    yield* server._changes.stream.where((r) => r.code == code);
  }

  @override
  Future<void> submit(
    String code,
    GameAction action, {
    required int index,
    required PlayerColor? nextTurn,
    required bool finished,
  }) async {
    final room = server._get(code);
    final me = room.colorOf(uid);
    // Same checks as firestore.rules.
    if (room.status != RoomStatus.playing) throw StateError('not playing');
    if (me == null) throw StateError('not in this room ($uid)');
    if (action is ForfeitAction) {
      if (action.player != me) throw StateError('quitting for someone else');
    } else if (action.auto) {
      // Standing in for an absent player (the real rules also check time).
      if (action.player != room.turn) throw StateError('standing in out of turn');
    } else {
      if (room.turn != me) throw StateError('not your turn ($uid)');
      if (action.player != me) throw StateError('acting for someone else');
    }
    if (index != room.actions.length) throw StateError('wrong index $index');
    final updated = server._copy(
      room,
      actions: [...room.actions, action],
      turn: nextTurn,
      clearTurn: nextTurn == null,
      status: finished ? RoomStatus.finished : null,
    );
    if (server.rejectNextSubmit) {
      server.rejectNextSubmit = false;
      server._changes.add(updated); // optimistic local update...
      await Future<void>.delayed(const Duration(milliseconds: 5));
      server._changes.add(room); // ...rolled back
      throw StateError('PERMISSION_DENIED');
    }
    server._put(server._copy(
      room,
      actions: [...room.actions, action],
      turn: nextTurn,
      clearTurn: nextTurn == null,
      status: finished ? RoomStatus.finished : null,
    ));
  }
}
