import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import '../online/invite.dart';
import '../online/room.dart';
import 'game_screen.dart';
import 'online_menu_screen.dart';
import 'palette.dart';
import 'token_view.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onlineBackend, this.inviteLinks});

  /// Null when online play isn't set up (no Firebase config).
  final RoomBackend? onlineBackend;

  /// Links the app was opened with (invite links), if any.
  final Stream<Uri>? inviteLinks;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StreamSubscription<Uri>? _links;

  @override
  void initState() {
    super.initState();
    _links = widget.inviteLinks?.listen(_onLink, onError: (Object _) {});
  }

  @override
  void dispose() {
    _links?.cancel();
    super.dispose();
  }

  /// Opened from an invite: show "Join game" with the code filled in, on top
  /// of whatever is open (a game in progress is kept, not thrown away).
  void _onLink(Uri uri) {
    final code = Invite.codeFrom(uri);
    if (code == null || !mounted) return;
    _openOnline(context, invitedCode: code);
  }

  void _startLocal(BuildContext context, int players) => _push(context, GameScreen.local(players));

  void _push(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _openOnline(BuildContext context, {String? invitedCode}) {
    final backend = widget.onlineBackend;
    if (backend == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Online play isn\'t set up yet')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OnlineMenuScreen(backend: backend, invitedCode: invitedCode)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final c in PlayerColor.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SizedBox(width: 36, height: 36, child: TokenView(color: c, size: 36)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Ludo Friends',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Roll, race and capture with friends',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 40),
                  Text('Play on this phone', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ModeButton(
                          label: '2 players',
                          colors: const [PlayerColor.red, PlayerColor.yellow],
                          onTap: () => _startLocal(context, 2),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ModeButton(
                          label: '4 players',
                          colors: PlayerColor.values,
                          onTap: () => _startLocal(context, 4),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Text('Play the computer', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ModeButton(
                          label: '1 opponent',
                          colors: const [PlayerColor.red, PlayerColor.yellow],
                          tonal: true,
                          onTap: () => _push(context, GameScreen.vsComputer(1)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ModeButton(
                          label: '3 opponents',
                          colors: PlayerColor.values,
                          tonal: true,
                          onTap: () => _push(context, GameScreen.vsComputer(3)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Text('Play online', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () => _openOnline(context),
                    icon: const Icon(Icons.public),
                    label: const Text('Create or join with a code'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({required this.label, required this.colors, required this.onTap, this.tonal = false});

  final String label;
  final List<PlayerColor> colors;
  final VoidCallback onTap;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
    final content = Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final c in colors)
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: c.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ],
      );
    return tonal
        ? FilledButton.tonal(onPressed: onTap, style: style, child: content)
        : FilledButton(onPressed: onTap, style: style, child: content);
  }
}
