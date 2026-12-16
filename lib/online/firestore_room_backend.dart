import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../engine/engine.dart';
import 'room.dart';
import '../l10n/strings.dart';

/// Rooms stored in Cloud Firestore, players identified by anonymous sign-in.
/// The anonymous account stays on the phone, so reopening the app and
/// joining the same code gives you your seat back.
class FirestoreRoomBackend implements RoomBackend {
  FirestoreRoomBackend({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// Rooms are cleaned up this long after they were created.
  static const roomLifetime = Duration(days: 2);

  @override
  String get uid => _auth.currentUser!.uid;

  @override
  Future<void> react(String code, String emoji, int n) =>
      _ref(code).update({'reactions.$uid': {'e': emoji, 'n': n}});

  @override
  Future<void> sendChat(String code, String text, int n) => _ref(code).update({
        'chat': FieldValue.arrayUnion([
          {'u': uid, 't': text, 'n': n},
        ]),
      });

  bool _tidied = false;

  @override
  Future<void> signIn() async {
    if (_auth.currentUser == null) await _auth.signInAnonymously();
    if (!_tidied) {
      _tidied = true;
      deleteExpiredRooms(); // in the background; never holds up the player
    }
  }

  /// Delete up to [limit] rooms whose expiry time has passed. Every phone
  /// does a little of this when it goes online, which keeps the database
  /// tidy without a paid server-side clean-up job.
  Future<int> deleteExpiredRooms({int limit = 20}) async {
    try {
      final old = await _db
          .collection('rooms')
          .where('expireAt', isLessThan: Timestamp.now())
          .limit(limit)
          .get();
      var deleted = 0;
      for (final doc in old.docs) {
        try {
          await doc.reference.delete();
          deleted++;
        } catch (_) {
          // Another phone got there first, or our clock is ahead: skip it.
        }
      }
      return deleted;
    } catch (_) {
      return 0; // offline or similar; try again next time
    }
  }

  DocumentReference<Map<String, dynamic>> _ref(String code) => _db.collection('rooms').doc(code);

  @override
  Future<String> createRoom({required int maxPlayers, required String name, GameKind game = GameKind.classic}) async {
    await signIn();
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = Room.generateCode();
      final ref = _ref(code);
      final created = await _db.runTransaction((tx) async {
        if ((await tx.get(ref)).exists) return false;
        tx.set(ref, {
          'hostUid': uid,
          'status': RoomStatus.lobby.name,
          'maxPlayers': maxPlayers,
          'game': game.name,
          'players': {
            uid: {'name': name, 'color': Room.seatOrder(maxPlayers).first.name},
          },
          'colors': <String>[],
          'actions': <Map<String, dynamic>>[],
          'turn': null,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          // Deleted automatically after this by the Firestore TTL policy.
          'expireAt': Timestamp.fromDate(DateTime.now().add(roomLifetime)),
        });
        return true;
      });
      if (created) return code;
    }
    throw RoomException(tr.couldNotCreate);
  }

  @override
  Future<Room> joinRoom(String code, {required String name}) async {
    await signIn();
    final ref = _ref(code);
    return _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw RoomException(tr.noGameFound(code));
      final room = Room.fromMap(code, snap.data()!);
      if (room.players.containsKey(uid)) return room; // rejoining
      if (room.status != RoomStatus.lobby) throw RoomException(tr.alreadyStarted);
      final color = room.nextFreeColor;
      if (color == null) throw RoomException(tr.gameFull);
      tx.update(ref, {
        'players.$uid': {'name': name, 'color': color.name},
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return Room(
        code: code,
        hostUid: room.hostUid,
        status: room.status,
        maxPlayers: room.maxPlayers,
        game: room.game,
        players: {
          ...room.players,
          uid: RoomPlayer(uid: uid, name: name, color: color),
        },
      );
    });
  }

  @override
  Future<void> startGame(String code) async {
    final ref = _ref(code);
    await _db.runTransaction((tx) async {
      final room = Room.fromMap(code, (await tx.get(ref)).data()!);
      if (room.hostUid != uid) throw RoomException(tr.onlyHostStarts);
      if (!room.canStart) throw RoomException(tr.waitingForMore);
      final colors = room.seated.map((p) => p.color).toList();
      tx.update(ref, {
        'status': RoomStatus.playing.name,
        'colors': colors.map((c) => c.name).toList(),
        'turn': colors.first.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Stream<Room> watch(String code) => _ref(code)
      .snapshots()
      .where((s) => s.exists)
      .map((s) => Room.fromMap(code, s.data()!));

  @override
  Future<void> submit(
    String code,
    GameAction action, {
    required int index,
    required PlayerColor? nextTurn,
    required bool finished,
  }) =>
      _ref(code).update({
        'actions': FieldValue.arrayUnion([Room.actionEntry(action, index)]),
        'turn': nextTurn?.name,
        if (finished) 'status': RoomStatus.finished.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
