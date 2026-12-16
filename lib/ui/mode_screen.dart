import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../engine/engine.dart';
import '../l10n/strings.dart';
import '../online/room.dart';
import '../snakes/snakes_game.dart';
import '../snakes/snakes_screen.dart';
import 'game_cards.dart';
import 'game_screen.dart';
import 'home_widgets.dart';
import 'online_menu_screen.dart';

enum GameKind { classic, snakes }

/// The second page: how to play the chosen game (on this phone, against
/// the computer, or online) and with how many players.
class ModeScreen extends StatefulWidget {
  const ModeScreen({super.key, required this.kind, this.onlineBackend});

  final GameKind kind;
  final RoomBackend? onlineBackend;

  @override
  State<ModeScreen> createState() => _ModeScreenState();
}

class _ModeScreenState extends State<ModeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  void _push(Widget screen) {
    Haptics.medium();
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _openOnline() {
    final backend = widget.onlineBackend;
    if (backend == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.onlineNotSetUp)));
      return;
    }
    _push(OnlineMenuScreen(backend: backend));
  }

  @override
  Widget build(BuildContext context) {
    final snakes = widget.kind == GameKind.snakes;
    final cards = snakes ? _snakeCards() : _classicCards();
    return Scaffold(
      body: AnimatedBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                children: [
                  Row(
                    children: [
                      RoundIcon(icon: Icons.arrow_back_rounded, tooltip: MaterialLocalizations.of(context).backButtonTooltip, onTap: () => Navigator.pop(context)),
                    ],
                  ),
                  entrance(
                    _enter,
                    0,
                    Center(
                      child: SizedBox(
                        width: 150,
                        height: 150,
                        child: Hero(tag: widget.kind, child: snakes ? const SnakesArt() : const ClassicArt()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  entrance(
                    _enter,
                    0,
                    Text(
                      snakes ? tr.snakeLudo : tr.classicLudo,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        shadows: [Shadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 3))],
                      ),
                    ),
                  ),
                  entrance(
                    _enter,
                    1,
                    Text(
                      tr.howToPlay,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 20),
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    entrance(_enter, i + 2, cards[i]),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _classicCards() => [
        ModeCard(
          icon: Icons.groups_rounded,
          title: tr.playOnPhone,
          subtitle: tr.passAndPlay,
          colors: const [Color(0xFFFF7043), Color(0xFFE53935)],
          actions: [
            Choice(label: tr.players(2), seats: const [PlayerColor.red, PlayerColor.yellow], onTap: () => _push(GameScreen.local(2))),
            Choice(label: tr.players(4), seats: PlayerColor.values, onTap: () => _push(GameScreen.local(4))),
          ],
        ),
        ModeCard(
          icon: Icons.smart_toy_rounded,
          title: tr.playComputer,
          subtitle: tr.vsComputerHint,
          colors: const [Color(0xFF26A69A), Color(0xFF2E7D32)],
          actions: [
            Choice(label: tr.opponents(1), seats: const [PlayerColor.red, PlayerColor.yellow], onTap: () => _push(GameScreen.vsComputer(1))),
            Choice(label: tr.opponents(3), seats: PlayerColor.values, onTap: () => _push(GameScreen.vsComputer(3))),
          ],
        ),
        ModeCard(
          icon: Icons.public_rounded,
          title: tr.playOnline,
          subtitle: tr.onlineHint,
          colors: const [Color(0xFF42A5F5), Color(0xFF3949AB)],
          actions: [Choice(label: tr.onlineButton, icon: Icons.qr_code_2_rounded, onTap: _openOnline)],
        ),
      ];

  List<Widget> _snakeCards() => [
        ModeCard(
          icon: Icons.groups_rounded,
          title: tr.playOnPhone,
          subtitle: tr.passAndPlay,
          colors: const [Color(0xFFFF7043), Color(0xFFE53935)],
          actions: [
            for (final n in [2, 3, 4])
              Choice(label: tr.players(n), seats: SnakesState.seatsFor(n), onTap: () => _push(SnakesScreen.local(n))),
          ],
        ),
        ModeCard(
          icon: Icons.smart_toy_rounded,
          title: tr.playComputer,
          subtitle: tr.vsComputerHint,
          colors: const [Color(0xFF26A69A), Color(0xFF2E7D32)],
          actions: [
            for (final n in [1, 2, 3])
              Choice(label: tr.opponents(n), seats: SnakesState.seatsFor(n + 1), onTap: () => _push(SnakesScreen.vsComputer(n))),
          ],
        ),
        Text(
          tr.onlineClassicOnly,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13),
        ),
      ];
}
