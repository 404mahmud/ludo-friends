import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import '../game/game_controller.dart';
import '../game/local_game_controller.dart';
import '../game/online_game_controller.dart';
import '../online/room.dart';
import 'board_view.dart';
import 'dice_view.dart';
import 'palette.dart';
import 'sfx.dart';
import 'token_view.dart';
import 'turn_timer_bar.dart';

/// The board, a corner panel per player, and a status line. Works for both
/// pass-and-play and online games; the controller decides who may act.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.title,
    required this.create,
    this.leaveMessage = 'This game will be lost.',
    this.rematch,
  });

  /// Pass-and-play on this phone.
  factory GameScreen.local(int playerCount) => GameScreen(
        title: '$playerCount-player game',
        create: () => LocalGameController(playerCount: playerCount),
        rematch: () => GameScreen.local(playerCount),
      );

  /// You (red) against [opponents] computer players.
  factory GameScreen.vsComputer(int opponents) {
    final players = opponents + 1;
    final colors = GameState.newGame(playerCount: players).players;
    return GameScreen(
      title: opponents == 1 ? 'You vs computer' : 'You vs $opponents computers',
      create: () => LocalGameController(
        playerCount: players,
        bots: colors.where((c) => c != PlayerColor.red).toSet(),
      ),
      rematch: () => GameScreen.vsComputer(opponents),
    );
  }

  final String title;
  final GameController Function() create;
  final String leaveMessage;

  /// Builds a fresh screen for "Play again", or null to offer only "Home".
  final GameScreen Function()? rematch;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final GameController game = widget.create()
    ..addListener(_onChange)
    ..onSound = _onSound;

  void _onSound(GameSound s) {
    Sfx.game(s);
    if (s == GameSound.capture) HapticFeedback.mediumImpact();
  }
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
    if (game.state.isOver) {
      Navigator.pop(context);
      return;
    }
    final g = game;
    if (g is OnlineGameController && g.state.active.contains(g.myColor)) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Leave game?'),
          content: Text(
            'Leave for now: the others keep playing and your turns are played '
            'for you until you come back. ${widget.leaveMessage}\n\n'
            'Quit: you are out of this game for good.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, 'stay'), child: const Text('Stay')),
            TextButton(onPressed: () => Navigator.pop(context, 'quit'), child: const Text('Quit game')),
            FilledButton(onPressed: () => Navigator.pop(context, 'leave'), child: const Text('Leave for now')),
          ],
        ),
      );
      if (choice == 'quit') await g.forfeit();
      if ((choice == 'quit' || choice == 'leave') && mounted) Navigator.pop(context);
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave game?'),
        content: Text(widget.leaveMessage),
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
    final rematch = widget.rematch;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(game.winnerTitle(), textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < ranks.length; i++)
              ListTile(
                dense: true,
                leading: SizedBox(width: 28, height: 28, child: TokenView(color: ranks[i], size: 28)),
                title: Text(game.nameOf(ranks[i]), style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: Text(
                  game.state.forfeited.contains(ranks[i]) ? 'Left' : ordinals[i],
                  style: Theme.of(dialogContext).textTheme.titleMedium,
                ),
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
          if (rematch != null)
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => rematch()));
              },
              child: const Text('Play again'),
            ),
        ],
      ),
    );
  }

  Future<void> _pickReaction() async {
    final g = game;
    if (g is! OnlineGameController) return;
    final emoji = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in reactionEmoji)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.pop(context, e),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(e, style: const TextStyle(fontSize: 36)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (emoji != null) await g.react(emoji);
  }

  String _status() {
    final s = game.state;
    final g = game;
    if (s.isOver) return g.winnerTitle();
    if (g is OnlineGameController && g.error != null) return g.error!;
    if (g.notice != null) return g.notice!;
    if (g.rolling) return '${g.nameOf(g.diceOwner)} is rolling...';
    if (!g.isMyTurn) return 'Waiting for ${g.nameOf(s.currentPlayer)}...';
    final who = g.me != null ? 'Your turn' : '${g.nameOf(s.currentPlayer)}\'s turn';
    return s.phase == TurnPhase.roll ? '$who: tap the dice' : '$who: tap a glowing token';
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
          title: Text(widget.title),
          actions: [
            if (game is OnlineGameController && (game as OnlineGameController).myColor != null)
              IconButton(
                tooltip: 'Send a reaction',
                icon: const Icon(Icons.add_reaction_outlined),
                onPressed: _pickReaction,
              ),
            ValueListenableBuilder(
              valueListenable: Sfx.on,
              builder: (context, on, _) => IconButton(
                tooltip: on ? 'Sound off' : 'Sound on',
                icon: Icon(on ? Icons.volume_up : Icons.volume_off),
                onPressed: () => Sfx.on.value = !on,
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: game,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Spacer(),
                  Row(children: [_panel(_atCorner(0)), const SizedBox(width: 12), _panel(_atCorner(1), mirror: true)]),
                  const SizedBox(height: 12),
                  Flexible(
                    flex: 8,
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: RotatedBox(quarterTurns: _quarterTurns, child: BoardView(game: game)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [_panel(_atCorner(3)), const SizedBox(width: 12), _panel(_atCorner(2), mirror: true)]),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      _status(),
                      key: ValueKey(_status()),
                      textAlign: TextAlign.center,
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

  /// Clockwise quarter turns that bring your own yard to the bottom left.
  /// Unturned, the yards run red, green, yellow, blue clockwise from the
  /// top left.
  int get _quarterTurns {
    final me = game.me;
    return me == null ? 0 : (3 - me.index) % 4;
  }

  /// The colour whose yard is in [corner] (0 top left, then clockwise).
  PlayerColor _atCorner(int corner) => PlayerColor.values[(corner - _quarterTurns) % 4];

  /// A corner panel for [color]. Shows the dice when it's that player's turn.
  Widget _panel(PlayerColor color, {bool mirror = false}) {
    final s = game.state;
    if (!s.players.contains(color)) return const Expanded(child: SizedBox(height: 64));

    final g = game;
    final online = g is OnlineGameController ? g : null;
    final active = !s.isOver && game.diceOwner == color;
    final rank = s.rankings.indexOf(color);
    final left = s.forfeited.contains(color);
    final name = game.shortNameOf(color);
    final tag = left
        ? 'Left'
        : rank >= 0
            ? ordinals[rank]
            : game.tagOf(color);
    final showTimer = online != null && !s.isOver && s.currentPlayer == color;
    final align = mirror ? CrossAxisAlignment.end : CrossAxisAlignment.start;

    final children = [
      Opacity(
        opacity: left ? 0.35 : 1,
        child: SizedBox(width: 28, height: 28, child: TokenView(color: color, size: 28)),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: align,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              overflow: TextOverflow.ellipsis,
            ),
            if (tag != null)
              Text(
                tag,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tag == 'Away' || tag == 'Left' ? Colors.red.shade700 : color.dark,
                ),
              ),
            if (showTimer) ...[
              const SizedBox(height: 4),
              TurnTimerBar(startedAt: online.turnStartedAt, limit: online.turnTimeout, color: color.dark),
            ],
          ],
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

    final bubble = online?.bubbles[color];
    return Expanded(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _panelBox(color, active, mirror ? children.reversed.toList() : children),
          if (bubble != null)
            Positioned(
              top: -18,
              left: mirror ? null : 40,
              right: mirror ? 40 : null,
              child: _ReactionBubble(key: ValueKey('${color.name}-${bubble.n}'), emoji: bubble.emoji),
            ),
        ],
      ),
    );
  }

  Widget _panelBox(PlayerColor color, bool active, List<Widget> children) {
    return SizedBox(
      width: double.infinity,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: active ? color.light : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? color.color : Colors.transparent, width: 3),
        ),
        child: Row(children: children),
      ),
    );
  }
}

/// An emoji that pops up over a player's panel, then fades away.
class _ReactionBubble extends StatelessWidget {
  const _ReactionBubble({super.key, required this.emoji});

  final String emoji;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: OnlineGameController.bubbleTime,
      builder: (context, t, child) {
        final scale = t < 0.12 ? Curves.easeOutBack.transform(t / 0.12) : 1.0;
        final opacity = t > 0.8 ? (1 - t) / 0.2 : 1.0;
        return Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -12 * t),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(blurRadius: 6, color: Color(0x33000000), offset: Offset(0, 2))],
        ),
        child: Text(emoji, style: const TextStyle(fontSize: 30)),
      ),
    );
  }
}
