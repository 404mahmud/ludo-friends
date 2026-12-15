import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import '../game/local_game_controller.dart';
import 'board_view.dart';
import 'dice_view.dart';
import 'palette.dart';
import 'token_view.dart';

/// Pass-and-play game on one phone.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final LocalGameController game =
      LocalGameController(playerCount: widget.playerCount)..addListener(_onChange);
  bool _resultsShown = false;

  void _onChange() {
    if (game.state.isOver && !_resultsShown) {
      _resultsShown = true;
      Future.delayed(const Duration(milliseconds: 700), () {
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

  Future<void> _roll() async {
    HapticFeedback.lightImpact();
    await game.roll();
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave game?'),
        content: const Text('This game will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Leave')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  void _showResults() {
    final ranks = game.state.rankings;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text('${ranks.first.label} wins!', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < ranks.length; i++)
              ListTile(
                dense: true,
                leading: SizedBox(width: 28, height: 28, child: TokenView(color: ranks[i], size: 28)),
                title: Text(ranks[i].label, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: Text(ordinals[i], style: Theme.of(dialogContext).textTheme.titleMedium),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context);
            },
            child: const Text('Home'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => GameScreen(playerCount: widget.playerCount)),
              );
            },
            child: const Text('Play again'),
          ),
        ],
      ),
    );
  }

  String _status() {
    final s = game.state;
    if (s.isOver) return '${s.rankings.first.label} wins!';
    if (game.notice != null) return game.notice!;
    if (game.rolling) return 'Rolling...';
    final who = s.currentPlayer.label;
    return s.phase == TurnPhase.roll ? '$who\'s turn: tap the dice' : '$who: tap a glowing token';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(title: Text('${widget.playerCount}-player game')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: game,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Spacer(),
                  Row(children: [_panel(PlayerColor.red), const SizedBox(width: 12), _panel(PlayerColor.green, mirror: true)]),
                  const SizedBox(height: 12),
                  Flexible(flex: 8, child: AspectRatio(aspectRatio: 1, child: BoardView(game: game))),
                  const SizedBox(height: 12),
                  Row(children: [_panel(PlayerColor.blue), const SizedBox(width: 12), _panel(PlayerColor.yellow, mirror: true)]),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      _status(),
                      key: ValueKey(_status()),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A corner panel for [color]. Shows the dice when it's that player's turn.
  Widget _panel(PlayerColor color, {bool mirror = false}) {
    final s = game.state;
    if (!s.players.contains(color)) return const Expanded(child: SizedBox(height: 64));

    final active = !s.isOver && game.diceOwner == color;
    final rank = s.rankings.indexOf(color);
    final children = [
      SizedBox(width: 28, height: 28, child: TokenView(color: color, size: 28)),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          rank >= 0 ? '${color.label} · ${ordinals[rank]}' : color.label,
          textAlign: mirror ? TextAlign.right : TextAlign.left,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      const SizedBox(width: 8),
      if (active)
        DiceView(
          value: game.diceValue,
          size: 48,
          rolling: game.rolling,
          canRoll: game.canRoll,
          accent: color.dark,
          onTap: _roll,
        )
      else
        const SizedBox(width: 48, height: 48),
    ];

    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: active ? color.light : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? color.color : Colors.transparent, width: 3),
        ),
        child: Row(children: mirror ? children.reversed.toList() : children),
      ),
    );
  }
}
