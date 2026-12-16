import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import '../game/game_controller.dart';
import '../game/local_game_controller.dart';
import '../game/online_game_controller.dart';
import 'board_view.dart';
import 'dice_view.dart';
import 'palette.dart';
import 'sfx.dart';
import 'stickers.dart';
import 'token_view.dart';
import 'turn_timer_bar.dart';
import 'winner_screen.dart';
import '../app_settings.dart';
import '../l10n/strings.dart';
import 'settings_sheet.dart';
import 'online_social.dart';

/// The board, a corner panel per player, and a status line. Works for both
/// pass-and-play and online games; the controller decides who may act.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.title,
    required this.create,
    this.leaveMessage,
    this.rematch,
  });

  /// Pass-and-play on this phone.
  factory GameScreen.local(int playerCount) => GameScreen(
        title: tr.localTitle(playerCount),
        create: () => LocalGameController(playerCount: playerCount),
        rematch: () => GameScreen.local(playerCount),
      );

  /// You (red) against [opponents] computer players.
  factory GameScreen.vsComputer(int opponents) {
    final players = opponents + 1;
    final colors = GameState.newGame(playerCount: players).players;
    return GameScreen(
      title: tr.vsComputerTitle(opponents),
      create: () => LocalGameController(
        playerCount: players,
        bots: colors.where((c) => c != PlayerColor.red).toSet(),
      ),
      rematch: () => GameScreen.vsComputer(opponents),
    );
  }

  final String title;
  final GameController Function() create;
  final String? leaveMessage;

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
    Haptics.tap();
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
          title: Text(tr.leaveGame),
          content: Text(tr.leaveOnlineBody(widget.leaveMessage ?? tr.gameWillBeLost)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, 'stay'), child: Text(tr.stay)),
            TextButton(onPressed: () => Navigator.pop(context, 'quit'), child: Text(tr.quitGame)),
            FilledButton(onPressed: () => Navigator.pop(context, 'leave'), child: Text(tr.leaveForNow)),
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
        title: Text(tr.leaveGame),
        content: Text(widget.leaveMessage ?? tr.gameWillBeLost),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.stay)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr.leave)),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  Future<void> _showResults() async {
    final rematch = widget.rematch;
    final info = WinnerInfo(
      rankings: game.state.rankings,
      title: game.winnerTitle(),
      nameOf: game.nameOf,
      forfeited: game.state.forfeited,
    );
    final choice = await showWinnerScreen(context, info, canRematch: rematch != null);
    if (!mounted) return;
    if (choice == 'again' && rematch != null) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => rematch()));
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _pickReaction() async {
    final g = game;
    if (g is OnlineGameController) await pickSticker(context, g);
  }

  Future<void> _openChat() async {
    final g = game;
    if (g is OnlineGameController) await openChat(context, g);
  }

  String _status() {
    final s = game.state;
    final g = game;
    if (s.isOver) return g.winnerTitle();
    if (g is OnlineGameController && g.error != null) return g.error!;
    if (g.notice != null) return g.notice!;
    if (g.rolling) return tr.rolling(g.nameOf(g.diceOwner));
    if (!g.isMyTurn) return tr.waitingFor(g.nameOf(s.currentPlayer));
    final who = g.me != null ? tr.yourTurn : tr.turnOf(g.nameOf(s.currentPlayer));
    return '$who: ${s.phase == TurnPhase.roll ? tr.tapDice : tr.tapToken}';
  }


  @override
  Widget build(BuildContext context) {
    final g = game;
    final online = g is OnlineGameController && g.myColor != null ? g : null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            if (online != null) ...[
              IconButton(
                tooltip: tr.chat,
                icon: ListenableBuilder(
                  listenable: online,
                  builder: (context, _) => Badge(
                    isLabelVisible: online.unreadChat > 0,
                    label: Text('${online.unreadChat}'),
                    child: const Icon(Icons.chat_bubble_outline),
                  ),
                ),
                onPressed: _openChat,
              ),
              IconButton(
                tooltip: tr.sendSticker,
                icon: const Icon(Icons.add_reaction_outlined),
                onPressed: _pickReaction,
              ),
            ],
            IconButton(
              tooltip: tr.settings,
              icon: const Icon(Icons.tune),
              onPressed: () => showSettingsSheet(context),
            ),
          ],
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: game,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  const Spacer(),
                  _rowPadding(Row(children: [_panel(_atCorner(0)), const SizedBox(width: 12), _panel(_atCorner(1), mirror: true)])),
                  const SizedBox(height: 10),
                  Flexible(
                    flex: 8,
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: BoardView(game: game, turns: _quarterTurns, overlay: _popup()),
                          ),
                          if (online?.chatToast case final m?)
                            Positioned(left: 8, right: 8, top: 8, child: ChatToast(game: online!, message: m, onTap: _openChat)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _rowPadding(Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _panel(_atCorner(3)),
                      const SizedBox(width: 10),
                      _dice(),
                      const SizedBox(width: 10),
                      _panel(_atCorner(2), mirror: true),
                    ],
                  )),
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

  Widget _rowPadding(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: child);

  /// A player's colour as a panel background, toned down in dark mode.
  Color _tint(PlayerColor c) => Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(c.dark, Colors.black, 0.35)!
      : c.light;

  /// The sticker someone just sent, popping out of the middle of the board.
  Widget? _popup() {
    final g = game;
    if (g is! OnlineGameController) return null;
    final p = g.popup;
    if (p == null) return null;
    return StickerPopup(
      key: ValueKey(p.key),
      id: p.reaction.emoji,
      label: g.shortNameOf(p.from),
      duration: OnlineGameController.bubbleTime,
    );
  }

  /// The one shared dice, at the bottom centre, in the colour of whoever
  /// is rolling.
  Widget _dice() {
    final s = game.state;
    final owner = game.diceOwner;
    final live = !s.isOver;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: live ? _tint(owner) : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: live ? owner.color : Colors.transparent, width: 3),
        boxShadow: [
          if (game.canRoll) BoxShadow(color: owner.color.withValues(alpha: 0.6), blurRadius: 14, spreadRadius: 1),
        ],
      ),
      child: DiceView(
        value: game.diceValue,
        size: 92,
        rolling: game.rolling,
        canRoll: game.canRoll,
        accent: owner.dark,
        onTap: _roll,
      ),
    );
  }

  /// Clockwise quarter turns that bring your own yard to the bottom left.
  /// Unturned, the yards run green, red, blue, yellow clockwise from the
  /// top left.
  int get _quarterTurns {
    final me = game.me;
    return me == null ? 0 : (3 - me.index) % 4;
  }

  /// The colour whose yard is in [corner] (0 top left, then clockwise).
  PlayerColor _atCorner(int corner) => PlayerColor.values[(corner - _quarterTurns) % 4];

  /// A panel naming the player whose yard is in that corner.
  Widget _panel(PlayerColor color, {bool mirror = false}) {
    final s = game.state;
    if (!s.players.contains(color)) return const Expanded(child: SizedBox(height: 56));

    final g = game;
    final online = g is OnlineGameController ? g : null;
    final active = !s.isOver && game.diceOwner == color;
    final rank = s.rankings.indexOf(color);
    final left = s.forfeited.contains(color);
    final name = game.shortNameOf(color);
    final tag = left
        ? tr.left
        : rank >= 0
            ? tr.ordinal(rank)
            : game.tagOf(color);
    final showTimer = online != null && !s.isOver && s.currentPlayer == color;
    final align = mirror ? CrossAxisAlignment.end : CrossAxisAlignment.start;

    final children = [
      Opacity(
        opacity: left ? 0.35 : 1,
        child: SizedBox(width: 30, height: 30, child: TokenView(color: color, size: 30)),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Column(
          crossAxisAlignment: align,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              overflow: TextOverflow.ellipsis,
            ),
            if (tag != null)
              Text(
                tag,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tag == tr.away || tag == tr.left
                      ? Colors.red.shade400
                      : Theme.of(context).brightness == Brightness.dark
                          ? color.light
                          : color.dark,
                ),
              ),
            if (showTimer) ...[
              const SizedBox(height: 4),
              TurnTimerBar(startedAt: online.turnStartedAt, limit: online.turnTimeout, color: color.dark),
            ],
          ],
        ),
      ),
    ];

    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: active ? _tint(color) : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? color.color : Colors.transparent, width: 3),
        ),
        child: Row(children: mirror ? children.reversed.toList() : children),
      ),
    );
  }
}
