import 'dart:async';

import 'package:flutter/foundation.dart';

import '../engine/engine.dart';
import '../l10n/strings.dart';
import '../online/room.dart';
import 'game_controller.dart' show GameSound;

/// Chat and sticker reactions for an online game, shared by Classic Ludo
/// and Snake Ludo. The game calls [initSocial] once, [updateSocial] with
/// every room update, and [disposeSocial] when done.
mixin RoomSocial on ChangeNotifier {
  RoomBackend get backend;
  Room get room;
  PlayerColor? get myColor;
  String shortNameOf(PlayerColor c);
  void Function(GameSound sound)? get onSound;
  bool get disposed;
  void notify();

  /// How long a reaction stays on screen.
  static const bubbleTime = Duration(milliseconds: 2500);

  /// Emoji currently floating over each player's panel.
  final Map<PlayerColor, Reaction> bubbles = {};
  final Map<String, int> _seenReactions = {};
  final Map<PlayerColor, Timer> _bubbleTimers = {};
  int _myReactions = 0;
  DateTime _lastReaction = DateTime(2000);

  /// The sticker popping out of the middle of the board, if any. [key]
  /// changes with every new sticker so the animation restarts.
  ({PlayerColor from, Reaction reaction, int key})? popup;
  int _popupKey = 0;
  Timer? _popupTimer;

  int _chatKnown = 0;
  int _chatRead = 0;
  Timer? _toastTimer;

  /// True while the chat sheet is open: new messages count as read.
  bool chatOpen = false;

  /// The newest message from someone else, shown briefly over the board.
  ChatMessage? chatToast;

  void initSocial(Room room) {
    room.reactions.forEach((uid, r) => _seenReactions[uid] = r.n); // don't replay old ones
    _myReactions = room.reactions[backend.uid]?.n ?? 0;
    _chatKnown = room.chat.length;
    _chatRead = room.chat.length;
  }

  void updateSocial(Room room) {
    _checkReactions(room);
    _checkChat(room);
  }

  void disposeSocial() {
    _popupTimer?.cancel();
    _toastTimer?.cancel();
    for (final t in _bubbleTimers.values) {
      t.cancel();
    }
  }

  List<ChatMessage> get chat => room.chat;

  /// Messages from others that arrived since the chat was last open.
  int get unreadChat =>
      [for (var i = _chatRead; i < chat.length; i++) chat[i]].where((m) => m.uid != backend.uid).length;

  void markChatRead() {
    _chatRead = chat.length;
    notify();
  }

  /// Display name for the sender of a chat message.
  String senderName(ChatMessage m) {
    final c = room.colorOf(m.uid);
    if (m.uid == backend.uid) return tr.you;
    return c == null ? tr.player : shortNameOf(c);
  }

  PlayerColor? senderColor(ChatMessage m) => room.colorOf(m.uid);

  /// Send a chat message. Returns false if it couldn't be sent.
  Future<bool> sendChat(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || myColor == null) return false;
    final message = clean.length > ChatMessage.maxLength ? clean.substring(0, ChatMessage.maxLength) : clean;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        // Numbered by position; if someone else wrote at the same moment the
        // server turns ours down and we try again with the next number.
        await backend.sendChat(room.code, message, room.chat.length);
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
      await backend.react(room.code, emoji, n);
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
}
