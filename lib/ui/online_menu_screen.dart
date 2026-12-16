import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../online/room.dart';
import 'lobby_screen.dart';

/// Pick a name, then create a game (and get a code) or join one with a code.
class OnlineMenuScreen extends StatefulWidget {
  const OnlineMenuScreen({super.key, required this.backend, this.invitedCode});

  final RoomBackend backend;

  /// Set when the app was opened from an invite link.
  final String? invitedCode;

  @override
  State<OnlineMenuScreen> createState() => _OnlineMenuScreenState();
}

class _OnlineMenuScreenState extends State<OnlineMenuScreen> {
  static const _nameKey = 'playerName';

  final _name = TextEditingController();
  late final _code = TextEditingController(text: widget.invitedCode);
  int _players = 2;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted && _name.text.isEmpty) _name.text = prefs.getString(_nameKey) ?? '';
    });
    // Sign in early (also tidies up expired rooms). Failures surface later,
    // when the player actually creates or joins a game.
    widget.backend.signIn().catchError((_) {});
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  String? get _cleanName {
    final n = _name.text.trim();
    if (n.isEmpty) {
      _toast('Enter your name first');
      return null;
    }
    return n.length > 16 ? n.substring(0, 16) : n;
  }

  void _toast(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _run(Future<String> Function(String name) task) async {
    final name = _cleanName;
    if (name == null || _working) return;
    setState(() => _working = true);
    try {
      (await SharedPreferences.getInstance()).setString(_nameKey, name);
      final code = await task(name);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => LobbyScreen(backend: widget.backend, code: code)),
      );
    } on RoomException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('Something went wrong. Check your internet connection.');
      debugPrint('Online error: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _create() =>
      _run((name) => widget.backend.createRoom(maxPlayers: _players, name: name));

  Future<void> _join() => _run((name) async {
        final code = Room.normalizeCode(_code.text);
        if (code.length != Room.codeLength) {
          throw RoomException('Codes are ${Room.codeLength} characters long');
        }
        await widget.backend.joinRoom(code, name: name);
        return code;
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Play online')),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: _working,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                maxLength: 16,
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              if (widget.invitedCode != null) ...[
                const SizedBox(height: 8),
                Card(
                  color: theme.colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('You\'re invited!', style: theme.textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text('Enter your name above, then join game ${widget.invitedCode}.'),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _join,
                          icon: const Icon(Icons.login),
                          label: Text('Join game ${widget.invitedCode}'),
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              const SizedBox(height: 16),
              Text('Start a new game', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 2, label: Text('2 players')),
                  ButtonSegment(value: 4, label: Text('Up to 4 players')),
                ],
                selected: {_players},
                onSelectionChanged: (s) => setState(() => _players = s.first),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: const Text('Create game & get a code'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              ),
              const SizedBox(height: 32),
              Row(children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('or', style: theme.textTheme.bodyMedium),
                ),
                const Expanded(child: Divider()),
              ]),
              const SizedBox(height: 24),
              Text('Join a friend\'s game', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.w700),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                  LengthLimitingTextInputFormatter(Room.codeLength),
                ],
                decoration: const InputDecoration(
                  hintText: 'CODE',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _join(),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _join,
                icon: const Icon(Icons.login),
                label: const Text('Join game'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              ),
              if (_working) ...[
                const SizedBox(height: 24),
                const Center(child: CircularProgressIndicator()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
