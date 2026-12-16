import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../engine/engine.dart';
import '../game/game_controller.dart';
import '../l10n/strings.dart';
import '../ui/dice_view.dart';
import '../ui/palette.dart';
import '../ui/settings_sheet.dart';
import '../ui/sfx.dart';
import '../ui/token_view.dart';
import '../ui/winner_screen.dart';
import 'snakes_board.dart';
import 'snakes_controller.dart';
import 'snakes_game.dart';

/// A Snake Ludo game on this phone: players along the top, the board as
/// big as the screen allows (pinch to zoom in further), and the 3D dice
/// with a status line at the bottom.
class SnakesScreen extends StatefulWidget {
  const SnakesScreen({super.key, required this.create, required this.rematch});

  /// Pass-and-play for [players] people.
  factory SnakesScreen.local(int players) => SnakesScreen(
        create: () => SnakesController(playerCount: players),
        rematch: () => SnakesScreen.local(players),
      );

  /// You (red) against [opponents] computer players.
  factory SnakesScreen.vsComputer(int opponents) => SnakesScreen(
        create: () => SnakesController(
          playerCount: opponents + 1,
          bots: SnakesState.seatsFor(opponents + 1).where((c) => c != PlayerColor.red).toSet(),
        ),
        rematch: () => SnakesScreen.vsComputer(opponents),
      );

  final SnakesController Function() create;
  final SnakesScreen Function() rematch;

  @override
  State<SnakesScreen> createState() => _SnakesScreenState();
}

class _SnakesScreenState extends State<SnakesScreen> {
  late final SnakesController game = widget.create()
    ..addListener(_onChange)
    ..onSound = _onSound;
  bool _resultsShown = false;

  void _onSound(GameSound s) {
    Sfx.game(s);
    switch (s) {
      case GameSound.roll:
        Haptics.light();
      case GameSound.step:
        Haptics.tap();
      case GameSound.capture:
        Haptics.heavy();
      case GameSound.home:
        Haptics.medium();
      case GameSound.finish:
        Haptics.celebrate();
      case GameSound.reaction:
        Haptics.light();
    }
  }

  void _onChange() {
    if (game.state.isOver && !_resultsShown) {
      _resultsShown = true;
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) _showResults();
      });
    }
  }

  @override
  void dispose() {
    game
      ..removeListener(_onChange)
      ..dispose();
    super.dispose();
  }

  Future<void> _showResults() async {
    final choice = await showWinnerScreen(
      context,
      WinnerInfo(rankings: game.state.rankings, title: game.winnerTitle(), nameOf: game.nameOf),
      canRematch: true,
    );
    if (!mounted) return;
    if (choice == 'again') {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => widget.rematch()));
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _confirmLeave() async {
    if (game.state.isOver) {
      Navigator.pop(context);
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr.leaveGame),
        content: Text(tr.gameWillBeLost),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.stay)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr.leave)),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  Future<void> _roll() async {
    Haptics.tap();
    await game.roll();
  }

  Color _tint(PlayerColor c) => Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(c.dark, Colors.black, 0.35)!
      : c.light;

  String _status() {
    final g = game;
    final s = g.state;
    if (s.isOver) return g.winnerTitle();
    if (g.notice != null) return g.notice!;
    if (g.rolling) return tr.rolling(g.nameOf(s.current));
    if (!g.isMyTurn) return tr.waitingFor(g.nameOf(s.current));
    final who = g.me != null ? tr.yourTurn : tr.turnOf(g.nameOf(s.current));
    return '$who: ${tr.tapDice}';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr.snakeLudo),
          actions: [
            IconButton(tooltip: tr.settings, icon: const Icon(Icons.tune), onPressed: () => showSettingsSheet(context)),
          ],
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: game,
            builder: (context, _) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                  child: Row(
                    children: [
                      for (final p in game.state.players)
                        Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: _chip(p))),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // As wide as the screen; taller cells when there's
                      // room, so the numbers are bigger.
                      final w = box.maxWidth;
                      final h = box.maxHeight.clamp(0.0, w * 1.5);
                      return Center(
                        child: SizedBox(
                          width: w,
                          height: h,
                          child: InteractiveViewer(
                            maxScale: 3,
                            child: _board(Size(w, h)),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                _dice(),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      _status(),
                      key: ValueKey(_status()),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A player's name and square; the one whose turn it is lights up.
  Widget _chip(PlayerColor c) {
    final s = game.state;
    final active = !s.isOver && s.current == c;
    final pos = game.spotOf(c).square;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      decoration: BoxDecoration(
        color: active ? _tint(c) : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: active ? c.color : Colors.transparent, width: 3),
        boxShadow: [if (active) BoxShadow(color: c.color.withValues(alpha: 0.5), blurRadius: 10)],
      ),
      child: Row(
        children: [
          SizedBox(width: 28, height: 28, child: TokenView(color: c, size: 28, glow: active)),
          const SizedBox(width: 3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(game.shortNameOf(c), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    pos == 0 ? tr.start : tr.square(pos),
                    maxLines: 1,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: dark ? c.light : c.dark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _board(Size size) {
    final g = SnakesGeometry(size);
    final s = game.state;

    // Tokens on the board, grouped by square so they can sit side by side.
    final at = <PlayerColor, Offset>{};
    final groups = <int, List<PlayerColor>>{};
    for (final p in s.players) {
      final spot = game.spotOf(p);
      if (spot.via case final via?) {
        final ladder = SnakesBoard.ladders[via];
        at[p] = ladder != null
            ? Offset.lerp(g.centre(via), g.centre(ladder), spot.t)!
            : g.alongSnake(via, spot.t);
      } else if (spot.square > 0) {
        groups.putIfAbsent(spot.square, () => []).add(p);
      }
    }
    final sizes = <PlayerColor, double>{};
    for (final e in groups.entries) {
      final n = e.value.length;
      final c = g.centre(e.key);
      for (var i = 0; i < n; i++) {
        final d = g.cell * 0.2;
        final off = switch (n) {
          1 => Offset.zero,
          2 => Offset(i == 0 ? -d : d, i == 0 ? -d * 0.4 : d * 0.4),
          _ => Offset(i.isEven ? -d : d, i < 2 ? -d : d),
        };
        at[e.value[i]] = c + off;
        sizes[e.value[i]] = g.cell * (n == 1 ? 0.86 : 0.64);
      }
    }

    // The player whose turn it is is drawn last, on top.
    final order = s.players.where(at.containsKey).toList()
      ..sort((a, b) => (a == s.current ? 1 : 0).compareTo(b == s.current ? 1 : 0));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: SnakesBoardPainter()))),
        for (final p in order)
          () {
            final size = sizes[p] ?? g.cell * 0.86;
            final c = at[p]!;
            final sliding = game.spotOf(p).via != null;
            return AnimatedPositioned(
              key: ValueKey(p),
              duration: Duration(milliseconds: sliding ? 30 : 150),
              curve: Curves.easeOut,
              left: c.dx - size / 2,
              top: c.dy - size / 2,
              width: size,
              height: size,
              child: IgnorePointer(
                child: TokenView(
                  color: p,
                  size: size,
                  glow: !s.isOver && s.current == p,
                  moving: game.isMoving(p),
                ),
              ),
            );
          }(),
      ],
    );
  }

  Widget _dice() {
    final s = game.state;
    final owner = s.current;
    final live = !s.isOver;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: live ? _tint(owner) : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: live ? owner.color : Colors.transparent, width: 3),
        boxShadow: [if (game.canRoll) BoxShadow(color: owner.color.withValues(alpha: 0.6), blurRadius: 14, spreadRadius: 1)],
      ),
      child: DiceView(
        value: game.diceValue,
        size: 86,
        rolling: game.rolling,
        canRoll: game.canRoll,
        accent: owner.dark,
        onTap: _roll,
      ),
    );
  }
}
