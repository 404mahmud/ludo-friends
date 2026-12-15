import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../engine/engine.dart';
import '../game/online_game_controller.dart';
import '../online/room.dart';
import 'game_screen.dart';
import 'palette.dart';
import 'token_view.dart';

/// Waiting room: shows the code to share and who has joined. Everyone moves
/// to the board as soon as the host starts (or straight away when rejoining
/// a game that is already under way).
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, required this.backend, required this.code});

  final RoomBackend backend;
  final String code;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  late final StreamSubscription<Room> _sub;
  Room? _room;
  bool _starting = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _sub = widget.backend.watch(widget.code).listen(_onRoom);
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  void _onRoom(Room room) {
    if (!mounted || _left) return;
    setState(() => _room = room);
    if (room.status != RoomStatus.lobby && room.colorOf(widget.backend.uid) != null) {
      _left = true;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => GameScreen(
            title: 'Game ${room.code}',
            create: () => OnlineGameController(backend: widget.backend, room: room),
            leaveMessage: 'You can come back to this game by joining with code ${room.code}.',
          ),
        ),
      );
    }
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await widget.backend.startGame(widget.code);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        setState(() => _starting = false);
      }
    }
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.code));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copied')));
  }

  void _share() => SharePlus.instance.share(ShareParams(
        text: 'Play Ludo with me! Open Ludo Friends, tap "Play online" and join with code ${widget.code}',
      ));

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Game lobby')),
      body: SafeArea(
        child: room == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text('Share this code with your friends', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: SelectableText(
                        room.code,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(onPressed: _copy, icon: const Icon(Icons.copy), label: const Text('Copy')),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(onPressed: _share, icon: const Icon(Icons.share), label: const Text('Share')),
                    ),
                  ]),
                  const SizedBox(height: 32),
                  Text('Players (${room.players.length}/${room.maxPlayers})', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  for (final color in Room.seatOrder(room.maxPlayers)) _seat(room, color),
                  const SizedBox(height: 24),
                  if (room.hostUid == widget.backend.uid)
                    FilledButton(
                      onPressed: room.canStart && !_starting ? _start : null,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      child: Text(
                        !room.canStart
                            ? 'Waiting for players...'
                            : room.isFull
                                ? 'Start game'
                                : 'Start with ${room.players.length} players',
                      ),
                    )
                  else
                    Text(
                      'Waiting for the host to start the game...',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                ],
              ),
      ),
    );
  }

  Widget _seat(Room room, PlayerColor color) {
    final p = room.playerAt(color);
    final tags = [
      if (p?.uid == room.hostUid) 'host',
      if (p?.uid == widget.backend.uid) 'you',
    ];
    return ListTile(
      leading: SizedBox(width: 32, height: 32, child: TokenView(color: color, size: 32)),
      title: Text(
        p?.name ?? 'Waiting for a friend...',
        style: TextStyle(
          fontWeight: p == null ? FontWeight.normal : FontWeight.w600,
          color: p == null ? Theme.of(context).disabledColor : null,
        ),
      ),
      subtitle: Text(color.label),
      trailing: tags.isEmpty ? null : Chip(label: Text(tags.join(' · '))),
    );
  }
}
