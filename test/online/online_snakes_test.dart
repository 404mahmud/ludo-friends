import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/online/room.dart';
import 'package:ludo_friends/snakes/online_snakes_controller.dart';

import 'fake_room_backend.dart';

const red = PlayerColor.red;
const yellow = PlayerColor.yellow;

Future<void> settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}

int Function() dice(List<int> rolls) {
  final it = rolls.iterator;
  return () => (it..moveNext()).current;
}

void main() {
  late FakeServer server;
  late RoomBackend alice, bob;
  late String code;

  setUp(() async {
    server = FakeServer();
    alice = server.phone('alice');
    bob = server.phone('bob');
    code = await alice.createRoom(maxPlayers: 2, name: 'Alice', game: GameKind.snakes);
    await bob.joinRoom(code, name: 'Bob');
    await alice.startGame(code);
  });

  OnlineSnakesController phone(RoomBackend b, List<int> rolls, {Duration timeout = const Duration(seconds: 30)}) =>
      OnlineSnakesController(
        backend: b,
        room: server.rooms[code]!,
        rollDice: dice(rolls),
        turnTimeout: timeout,
        followUpDelay: Duration.zero,
        speed: 0,
      );

  test('the room remembers it is a Snake Ludo game', () async {
    final room = await bob.joinRoom(code, name: 'Bob');
    expect(room.game, GameKind.snakes);
    expect(server.rooms[code]!.game, GameKind.snakes);
  });

  test('a roll on one phone moves the token on both, then the turn passes', () async {
    final a = phone(alice, [1, 3]);
    final b = phone(bob, [2]);
    await settle();
    expect(a.canRoll, isTrue);
    expect(b.canRoll, isFalse);
    await b.roll(); // not bob's turn: ignored
    await a.roll(); // a 1: onto the board
    await settle();
    expect(server.rooms[code]!.actions, [const RollAction(red, 1)]);
    expect(b.state.positions[red], 1);
    expect(server.rooms[code]!.turn, yellow);
    expect(b.canRoll, isTrue);
    await b.roll(); // a 2 is not enough to start
    await settle();
    expect(a.state.positions[yellow], 0);
    await a.roll(); // 1 + 3 = 4, a ladder foot: up to 14
    await settle();
    expect(b.state.positions[red], 14);
    a.dispose();
    b.dispose();
  });

  test('a six passes the turn online too', () async {
    final a = phone(alice, [6]);
    final b = phone(bob, []);
    await settle();
    await a.roll();
    await settle();
    expect(server.rooms[code]!.turn, yellow);
    expect(a.canRoll, isFalse);
    expect(b.canRoll, isTrue);
    a.dispose();
    b.dispose();
  });

  test('if someone is away, another phone rolls for them', () async {
    // Both phones keep standing in for each other while the test waits,
    // so give them plenty of dice.
    final a = phone(alice, List.filled(200, 1), timeout: const Duration(milliseconds: 20));
    final b = phone(bob, [5, ...List.filled(200, 1)], timeout: const Duration(milliseconds: 20));
    await settle();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await settle();
    final actions = server.rooms[code]!.actions;
    expect(actions.first, const RollAction(red, 5, auto: true));
    expect(b.isAway(red), isTrue);
    expect(b.tagOf(red), 'Away');
    a.dispose();
    b.dispose();
  });

  test('quitting ends a 2-player game with the other player winning', () async {
    final a = phone(alice, []);
    final b = phone(bob, []);
    await settle();
    await b.forfeit();
    await settle();
    expect(a.state.isOver, isTrue);
    expect(a.state.winner, red);
    expect(server.rooms[code]!.status, RoomStatus.finished);
    expect(a.winnerTitle(), 'You win!');
    a.dispose();
    b.dispose();
  });

  test('chat and stickers work in Snake Ludo rooms', () async {
    final a = phone(alice, []);
    final b = phone(bob, []);
    await settle();
    expect(await b.sendChat('Hello!'), isTrue);
    await b.react('😂');
    await settle();
    expect(a.chat.single.text, 'Hello!');
    expect(a.unreadChat, 1);
    expect(a.bubbles[yellow]?.emoji, '😂');
    a.dispose();
    b.dispose();
  });

  test('rejoining mid-game shows the board as it is, without replaying', () async {
    final a = phone(alice, [1]);
    await settle();
    await a.roll();
    await settle();
    a.dispose();
    final again = phone(alice, []);
    expect(again.state.positions[red], 1);
    expect(again.diceValue, 1);
    expect(again.state.current, yellow);
    again.dispose();
  });
}
