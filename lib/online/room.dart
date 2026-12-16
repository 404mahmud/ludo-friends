import 'dart:math';

import '../engine/engine.dart';

enum RoomStatus { lobby, playing, finished }

/// Which game a room (or the players page) is for.
enum GameKind { classic, snakes }

class RoomPlayer {
  const RoomPlayer({required this.uid, required this.name, required this.color});

  final String uid;
  final String name;
  final PlayerColor color;
}

/// A sticker (or emoji) someone sent. [n] counts their reactions, so sending the same
/// emoji twice still shows twice.
typedef Reaction = ({String emoji, int n});

/// A short chat message. [n] is its position in the room's chat, which
/// keeps entries unique and in order.
class ChatMessage {
  const ChatMessage({required this.uid, required this.text, required this.n});

  final String uid;
  final String text;
  final int n;

  /// Longest message allowed (the security rules check this too).
  static const maxLength = 120;

  /// Most messages a room keeps.
  static const maxPerRoom = 300;
}

class RoomException implements Exception {
  RoomException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// An online game room, as stored in `rooms/{code}`.
///
/// The game itself is just [colors] plus the ordered [actions]; every phone
/// replays them through the engine to get the same board.
class Room {
  const Room({
    required this.code,
    required this.hostUid,
    required this.status,
    required this.maxPlayers,
    required this.players,
    this.colors = const [],
    this.actions = const [],
    this.turn,
    this.reactions = const {},
    this.chat = const [],
    this.game = GameKind.classic,
  });

  final String code;
  final String hostUid;
  final RoomStatus status;
  final int maxPlayers;

  /// Classic Ludo or Snake Ludo. Rooms from before Snake Ludo existed are
  /// classic.
  final GameKind game;

  /// Seated players by uid.
  final Map<String, RoomPlayer> players;

  /// Colours in play, fixed when the host starts the game.
  final List<PlayerColor> colors;
  final List<GameAction> actions;

  /// Whose turn it is (lets security rules check who may write next).
  final PlayerColor? turn;

  /// Each player's latest sticker reaction, by uid.
  final Map<String, Reaction> reactions;

  /// Chat messages, oldest first.
  final List<ChatMessage> chat;

  /// Characters for room codes: no 0/O or 1/I/L to avoid mix-ups.
  static const codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const codeLength = 6;

  static String generateCode([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(codeLength, (_) => codeAlphabet[r.nextInt(codeAlphabet.length)]).join();
  }

  /// Tidy what someone typed: upper-case, drop spaces and dashes.
  static String normalizeCode(String input) =>
      input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// Seats fill in this order: opposite corners first in a 2-player room.
  static List<PlayerColor> seatOrder(int maxPlayers) =>
      maxPlayers == 2 ? const [PlayerColor.red, PlayerColor.yellow] : PlayerColor.values;

  PlayerColor? get nextFreeColor {
    final taken = players.values.map((p) => p.color).toSet();
    for (final c in seatOrder(maxPlayers)) {
      if (!taken.contains(c)) return c;
    }
    return null;
  }

  bool get isFull => players.length >= maxPlayers;

  /// The host can start once two players are in (a 2-player room must be full).
  bool get canStart => status == RoomStatus.lobby && players.length >= 2;

  PlayerColor? colorOf(String uid) => players[uid]?.color;

  RoomPlayer? playerAt(PlayerColor c) {
    for (final p in players.values) {
      if (p.color == c) return p;
    }
    return null;
  }

  /// Players sorted by seat colour (clockwise).
  List<RoomPlayer> get seated =>
      players.values.toList()..sort((a, b) => a.color.index.compareTo(b.color.index));

  factory Room.fromMap(String code, Map<String, dynamic> m) {
    final players = <String, RoomPlayer>{};
    (m['players'] as Map<String, dynamic>? ?? {}).forEach((uid, v) {
      final p = v as Map<String, dynamic>;
      players[uid] = RoomPlayer(
        uid: uid,
        name: p['name'] as String? ?? 'Player',
        color: PlayerColor.values.byName(p['color'] as String),
      );
    });
    final rawActions = (m['actions'] as List<dynamic>? ?? [])
        .map((a) => Map<String, dynamic>.from(a as Map))
        .toList()
      ..sort((a, b) => (a['n'] as int).compareTo(b['n'] as int));
    final turn = m['turn'] as String?;
    return Room(
      code: code,
      hostUid: m['hostUid'] as String,
      status: RoomStatus.values.byName(m['status'] as String),
      maxPlayers: m['maxPlayers'] as int,
      game: GameKind.values.asNameMap()[m['game']] ?? GameKind.classic,
      players: players,
      colors: [
        for (final c in (m['colors'] as List<dynamic>? ?? [])) PlayerColor.values.byName(c as String),
      ],
      actions: rawActions.map(GameAction.fromJson).toList(),
      turn: turn == null ? null : PlayerColor.values.byName(turn),
      reactions: {
        for (final e in (m['reactions'] as Map<String, dynamic>? ?? {}).entries)
          if (e.value case {'e': final String emoji, 'n': final int n}) e.key: (emoji: emoji, n: n),
      },
      chat: [
        for (final m in (m['chat'] as List<dynamic>? ?? []))
          if (m case {'u': final String uid, 't': final String text, 'n': final int n})
            ChatMessage(uid: uid, text: text, n: n),
      ]..sort((a, b) => a.n.compareTo(b.n)),
    );
  }

  /// An action as stored in the room's `actions` array. The index `n` keeps
  /// entries unique and ordered.
  static Map<String, dynamic> actionEntry(GameAction action, int index) =>
      {...action.toJson(), 'n': index};
}

/// Where rooms live. [FirestoreRoomBackend] in the app; an in-memory fake in tests.
abstract interface class RoomBackend {
  /// This device's player id.
  String get uid;

  Future<void> signIn();

  /// Create a room and take the first seat. Returns the room code.
  Future<String> createRoom({required int maxPlayers, required String name, GameKind game = GameKind.classic});

  /// Take a free seat, or get your seat back if you were already in.
  Future<Room> joinRoom(String code, {required String name});

  /// Host only: lock in the players and begin.
  Future<void> startGame(String code);

  Stream<Room> watch(String code);

  /// Show [emoji] (a sticker id) to everyone in the room. [n] is this
  /// player's reaction count.
  Future<void> react(String code, String emoji, int n);

  /// Add chat message number [n] (the chat's current length).
  Future<void> sendChat(String code, String text, int n);

  /// Append the action numbered [index] and record whose turn is next.
  Future<void> submit(
    String code,
    GameAction action, {
    required int index,
    required PlayerColor? nextTurn,
    required bool finished,
  });
}
