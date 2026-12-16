import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/game/online_game_controller.dart';
import 'package:ludo_friends/online/room.dart';

import 'fake_room_backend.dart';

const red = PlayerColor.red;
const yellow = PlayerColor.yellow;

/// Let streams deliver and animations (zero-length at speed 0) finish.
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
  group('rooms', () {
    late FakeServer server;
    late RoomBackend alice, bob, cara;

    setUp(() {
      server = FakeServer();
      alice = server.phone('alice');
      bob = server.phone('bob');
      cara = server.phone('cara');
    });

    test('2-player room seats red then yellow and then is full', () async {
      final code = await alice.createRoom(maxPlayers: 2, name: 'Alice');
      final room = await bob.joinRoom(code, name: 'Bob');
      expect(room.colorOf('alice'), red);
      expect(room.colorOf('bob'), yellow);
      expect(room.canStart, isTrue);
      expect(() => cara.joinRoom(code, name: 'Cara'), throwsA(isA<RoomException>()));
    });

    test('4-player room seats clockwise and can start with 3', () async {
      final code = await alice.createRoom(maxPlayers: 4, name: 'Alice');
      await bob.joinRoom(code, name: 'Bob');
      final room = await cara.joinRoom(code, name: 'Cara');
      expect(room.seated.map((p) => p.color), [PlayerColor.green, red, PlayerColor.blue]);
      await alice.startGame(code);
      expect(server.rooms[code]!.colors, [PlayerColor.green, red, PlayerColor.blue]);
    });

    test('only the host can start, and nobody can join after', () async {
      final code = await alice.createRoom(maxPlayers: 4, name: 'Alice');
      await bob.joinRoom(code, name: 'Bob');
      expect(() => bob.startGame(code), throwsA(isA<RoomException>()));
      await alice.startGame(code);
      expect(() => cara.joinRoom(code, name: 'Cara'), throwsA(isA<RoomException>()));
    });

    test('rejoining gives you your seat back', () async {
      final code = await alice.createRoom(maxPlayers: 2, name: 'Alice');
      await bob.joinRoom(code, name: 'Bob');
      await alice.startGame(code);
      final again = await bob.joinRoom(code, name: 'Bob');
      expect(again.colorOf('bob'), yellow);
    });

    test('unknown code is a friendly error', () {
      expect(() => bob.joinRoom('NOPE42', name: 'Bob'), throwsA(isA<RoomException>()));
    });
  });

  group('playing online', () {
    late FakeServer server;
    late RoomBackend alice, bob;
    late String code;

    setUp(() async {
      server = FakeServer();
      alice = server.phone('alice');
      bob = server.phone('bob');
      code = await alice.createRoom(maxPlayers: 2, name: 'Alice');
      await bob.joinRoom(code, name: 'Bob');
      await alice.startGame(code);
    });

    OnlineGameController phone(RoomBackend b, List<int> rolls) => OnlineGameController(
          backend: b,
          room: server.rooms[code]!,
          rollDice: dice(rolls),
          speed: 0,
        );

    test('each phone only controls its own colour', () async {
      final a = phone(alice, [3]);
      final b = phone(bob, [2]);
      await settle();
      expect(a.myColor, red);
      expect(a.canRoll, isTrue);
      expect(b.canRoll, isFalse, reason: 'it is red\'s turn');
      await b.roll(); // ignored
      await settle();
      expect(server.rooms[code]!.actions, isEmpty);
      a.dispose();
      b.dispose();
    });

    test('a roll on one phone shows up on the other, then the turn passes', () async {
      final a = phone(alice, [3]);
      final b = phone(bob, [5]);
      await settle();

      await a.roll();
      await settle();

      expect(b.state.lastRoll, 3);
      expect(a.state.currentPlayer, yellow);
      expect(b.state.currentPlayer, yellow);
      expect(b.canRoll, isTrue);
      expect(a.canRoll, isFalse);
      expect(server.rooms[code]!.turn, yellow);
      a.dispose();
      b.dispose();
    });

    test('auto-move is sent by the roller and seen by both', () async {
      final a = phone(alice, [6, 2]);
      final b = phone(bob, []);
      await settle();

      await a.roll(); // 6: the only real option is to bring a token out
      await settle();
      expect(server.rooms[code]!.actions, [const RollAction(red, 6), const MoveAction(red, 0)]);
      expect(b.state.tokens[red], [0, -1, -1, -1]);
      expect(a.canRoll, isTrue, reason: 'a 6 earns another roll');

      await a.roll(); // 2: one token on the board, so it moves automatically
      await settle();
      expect(b.state.tokens[red], [2, -1, -1, -1]);
      expect(b.state.currentPlayer, yellow);
      a.dispose();
      b.dispose();
    });

    test('a real choice waits for the player to tap', () async {
      final a = phone(alice, [6, 6]);
      final b = phone(bob, []);
      await settle();
      await a.roll();
      await settle();
      await a.roll(); // second 6: move the token on, or bring another out
      await settle();
      expect(a.canMove, isTrue);
      expect(b.canMove, isFalse);
      await a.move(1);
      await settle();
      expect(b.state.tokens[red], [0, 0, -1, -1]);
      a.dispose();
      b.dispose();
    });

    test('rejoining mid-game rebuilds the board without replaying animations', () async {
      final a = phone(alice, [6, 4]);
      await settle();
      await a.roll();
      await settle();
      await a.roll();
      await settle();

      final again = phone(alice, []);
      expect(again.state.tokens[red], a.state.tokens[red]);
      expect(again.state.currentPlayer, a.state.currentPlayer);
      expect(again.busy, isFalse);
      a.dispose();
      again.dispose();
    });

    test('a move the server rejects is undone, and the player can try again', () async {
      final a = phone(alice, [3, 4]);
      final b = phone(bob, []);
      await settle();

      server.rejectNextSubmit = true;
      await a.roll();
      await settle();
      expect(a.error, isNotNull);
      expect(a.state.currentPlayer, red, reason: 'back to the server\'s state');
      expect(a.state.phase, TurnPhase.roll);
      expect(a.canRoll, isTrue);

      await a.roll();
      await settle();
      expect(server.rooms[code]!.actions, [const RollAction(red, 4)]);
      expect(b.state.lastRoll, 4);
      expect(b.state.currentPlayer, yellow);
      a.dispose();
      b.dispose();
    });

    test('a rejection that arrives mid-animation is undone too', () async {
      final a = OnlineGameController(
        backend: alice,
        room: server.rooms[code]!,
        rollDice: dice([3]),
        speed: 0.3, // the dice tumble (~135ms) outlasts the 5ms rollback
      );
      await settle();
      server.rejectNextSubmit = true;
      await a.roll();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(a.state.currentPlayer, red);
      expect(a.state.phase, TurnPhase.roll);
      expect(a.canRoll, isTrue);
      a.dispose();
    });

    test('if a player goes quiet, the other phone plays for them', () async {
      final a = OnlineGameController(
        backend: alice,
        room: server.rooms[code]!,
        rollDice: dice([3, 6, 2]),
        speed: 0,
        turnTimeout: const Duration(milliseconds: 40),
        followUpDelay: const Duration(milliseconds: 10),
      );
      await settle();
      await a.roll(); // red rolls 3, no moves: yellow's turn, but bob is gone
      for (var i = 0; i < 20 && server.rooms[code]!.actions.length < 4; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      final actions = server.rooms[code]!.actions;
      // Yellow: auto roll 6, auto move out, then the bonus roll (2) is auto too.
      expect(actions.sublist(1, 4), [
        const RollAction(yellow, 6, auto: true),
        const MoveAction(yellow, 0, auto: true),
        const RollAction(yellow, 2, auto: true),
      ]);
      await settle();
      expect(a.isAway(yellow), isTrue);
      a.dispose();
    });

    test('nobody stands in for you on your own turn', () async {
      final a = OnlineGameController(
        backend: alice,
        room: server.rooms[code]!,
        rollDice: dice([]),
        speed: 0,
        turnTimeout: const Duration(milliseconds: 20),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(server.rooms[code]!.actions, isEmpty, reason: 'red is alice herself');
      a.dispose();
    });

    test('quitting a 2-player game hands the win to the other player', () async {
      final a = phone(alice, []);
      final b = phone(bob, []);
      await settle();
      await b.forfeit();
      await settle();
      expect(a.state.isOver, isTrue);
      expect(a.state.rankings, [red, yellow]);
      expect(server.rooms[code]!.status, RoomStatus.finished);
      a.dispose();
      b.dispose();
    });

    test('reactions pop up on every phone, then fade', () async {
      final a = phone(alice, []);
      final b = phone(bob, []);
      await settle();
      await b.react('😂');
      await settle();
      expect(a.bubbles[yellow]?.emoji, '😂');
      expect(b.bubbles[yellow]?.emoji, '😂');
      await b.react('🔥'); // too soon after the last one: ignored
      await settle();
      expect(a.bubbles[yellow]?.emoji, '😂');
      await Future<void>.delayed(OnlineGameController.bubbleTime + const Duration(milliseconds: 50));
      expect(a.bubbles, isEmpty);
      a.dispose();
      b.dispose();
    });

    test('a sticker pops out of the middle of the board on every phone', () async {
      final a = phone(alice, []);
      final b = phone(bob, []);
      await settle();
      await b.react('obostha');
      await settle();
      expect(a.popup?.from, yellow);
      expect(a.popup?.reaction.emoji, 'obostha');
      expect(b.popup?.reaction.emoji, 'obostha');
      final first = a.popup!.key;
      await Future<void>.delayed(const Duration(milliseconds: 850));
      await b.react('khaisi');
      await settle();
      expect(a.popup?.reaction.emoji, 'khaisi');
      expect(a.popup!.key, isNot(first), reason: 'a new sticker restarts the animation');
      await Future<void>.delayed(OnlineGameController.bubbleTime + const Duration(milliseconds: 50));
      expect(a.popup, isNull);
      a.dispose();
      b.dispose();
    });

    test('chat messages reach the other phone, in order, and count as unread', () async {
      final a = phone(alice, []);
      final b = phone(bob, []);
      await settle();
      expect(await b.sendChat('  হাহাহা  '), isTrue);
      await settle();
      expect(await b.sendChat('again?'), isTrue);
      await settle();
      expect(a.chat.map((m) => m.text), ['হাহাহা', 'again?']);
      expect(a.chat.map((m) => m.n), [0, 1]);
      expect(a.unreadChat, 2);
      expect(a.chatToast?.text, 'again?');
      expect(a.senderName(a.chat.first), 'Bob');
      expect(b.senderName(b.chat.first), 'You');
      expect(b.unreadChat, 0, reason: 'your own messages are never unread');
      a.markChatRead();
      expect(a.unreadChat, 0);
      a.dispose();
      b.dispose();
    });

    test('empty chat messages are not sent; long ones are trimmed', () async {
      final a = phone(alice, []);
      await settle();
      expect(await a.sendChat('   '), isFalse);
      expect(await a.sendChat('x' * 500), isTrue);
      await settle();
      expect(server.rooms[code]!.chat.single.text.length, ChatMessage.maxLength);
      a.dispose();
    });

    test('a chat clash is retried with the next number', () async {
      final a = phone(alice, []);
      final b = phone(bob, []);
      await settle();
      // Bob's message lands on the server before Alice's phone has heard of it.
      await bob.sendChat(code, 'first', 0);
      expect(await a.sendChat('second'), isTrue);
      await settle();
      expect(server.rooms[code]!.chat.map((m) => m.text), ['first', 'second']);
      a.dispose();
      b.dispose();
    });

    test('old chat is not shown as new on joining', () async {
      await bob.sendChat(code, 'hello', 0);
      final a = phone(alice, []);
      await settle();
      expect(a.chat, hasLength(1));
      expect(a.unreadChat, 0);
      expect(a.chatToast, isNull);
      a.dispose();
    });

    test('old reactions are not replayed on joining', () async {
      final b = phone(bob, []);
      await settle();
      await b.react('👍');
      await settle();
      final a = phone(alice, []);
      await settle();
      expect(a.bubbles, isEmpty);
      a.dispose();
      b.dispose();
    });

    test('the board turns so your own colour is at the bottom', () {
      final a = phone(alice, []);
      final b = phone(bob, []);
      expect(a.me, red);
      expect(b.me, yellow);
      a.dispose();
      b.dispose();
    });

    test('names show who is who', () async {
      final a = phone(alice, []);
      expect(a.nameOf(red), 'Alice (you)');
      expect(a.nameOf(yellow), 'Bob');
      a.dispose();
    });
  });

  group('room data', () {
    test('codes avoid look-alike characters', () {
      for (var i = 0; i < 200; i++) {
        final code = Room.generateCode();
        expect(code.length, 6);
        expect(code, isNot(matches(RegExp('[01OIL]'))));
      }
    });

    test('typed codes are tidied', () {
      expect(Room.normalizeCode(' ab-c 12x '), 'ABC12X');
    });

    test('a stored room reads back, with actions in order', () {
      final room = Room.fromMap('ABC234', {
        'hostUid': 'alice',
        'status': 'playing',
        'maxPlayers': 2,
        'players': {
          'alice': {'name': 'Alice', 'color': 'red'},
          'bob': {'name': 'Bob', 'color': 'yellow'},
        },
        'colors': ['red', 'yellow'],
        'actions': [
          Room.actionEntry(const MoveAction(red, 0), 1),
          Room.actionEntry(const RollAction(red, 6), 0),
        ],
        'turn': 'red',
      });
      expect(room.actions, [const RollAction(red, 6), const MoveAction(red, 0)]);
      expect(room.playerAt(yellow)!.name, 'Bob');
      expect(room.turn, red);
    });
  });
}
