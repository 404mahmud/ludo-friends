import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import '../online/room.dart';
import 'game_screen.dart';
import 'online_menu_screen.dart';
import 'palette.dart';
import 'token_view.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.onlineBackend});

  /// Null when online play isn't set up (no Firebase config).
  final RoomBackend? onlineBackend;

  void _startLocal(BuildContext context, int players) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GameScreen.local(players)),
    );
  }

  void _openOnline(BuildContext context) {
    final backend = onlineBackend;
    if (backend == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Online play isn\'t set up yet')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OnlineMenuScreen(backend: backend)),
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
  const _ModeButton({required this.label, required this.colors, required this.onTap});

  final String label;
  final List<PlayerColor> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Column(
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
      ),
    );
  }
}
