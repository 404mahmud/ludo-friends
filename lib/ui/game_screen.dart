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
import 'stickers.dart';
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
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
          child: GridView.count(
            crossAxisCount: 3,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1,
            children: [
              for (final s in stickers)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.pop(context, s.id),
                  child: Center(child: FittedBox(child: StickerView(id: s.id, width: 110))),
                ),
            ],
          ),
        ),
      ),
    );
    if (id != null) await g.react(id);
  }

  Future<void> _openChat() async {
    final g = game;
    if (g is! OnlineGameController) return;
    g
      ..chatOpen = true
      ..chatToast = null
      ..markChatRead();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _ChatSheet(game: g),
    );
    g
      ..chatOpen = false
      ..markChatRead();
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
                tooltip: 'Chat',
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
                tooltip: 'Send a sticker',
                icon: const Icon(Icons.add_reaction_outlined),
                onPressed: _pickReaction,
              ),
            ],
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
                            Positioned(left: 8, right: 8, top: 8, child: _ChatToast(game: online!, message: m, onTap: _openChat)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _panel(_atCorner(3)),
                      const SizedBox(width: 10),
                      _dice(),
                      const SizedBox(width: 10),
                      _panel(_atCorner(2), mirror: true),
                    ],
                  ),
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
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: live ? owner.light : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: live ? owner.color : Colors.transparent, width: 3),
        boxShadow: [
          if (game.canRoll) BoxShadow(color: owner.color.withValues(alpha: 0.6), blurRadius: 14, spreadRadius: 1),
        ],
      ),
      child: DiceView(
        value: game.diceValue,
        size: 60,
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
        ? 'Left'
        : rank >= 0
            ? ordinals[rank]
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

/// A new chat message, shown briefly over the top of the board.
class _ChatToast extends StatelessWidget {
  const _ChatToast({required this.game, required this.message, required this.onTap});

  final OnlineGameController game;
  final ChatMessage message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = game.senderColor(message);
    return TweenAnimationBuilder<double>(
      key: ValueKey(message.n),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 250),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, -12 * (1 - t)), child: child),
      ),
      child: Material(
        color: Colors.white,
        elevation: 6,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.chat_bubble, size: 18, color: color?.color ?? Colors.grey),
                const SizedBox(width: 8),
                Text('${game.senderName(message)}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                Expanded(child: Text(message.text, maxLines: 2, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Quick phrases for the chat, one tap to send.
const quickChat = [
  'তাড়াতাড়ি খেলো!',
  'ভালো চাল!',
  'হাহাহা 😂',
  'এক মিনিট',
  'আবার খেলবা?',
  'Good game!',
];

/// The chat: messages, quick phrases and a text box.
class _ChatSheet extends StatefulWidget {
  const _ChatSheet({required this.game});

  final OnlineGameController game;

  @override
  State<_ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<_ChatSheet> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    final ok = await widget.game.sendChat(text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) {
      _text.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't send. Try again.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          children: [
            Expanded(
              child: ListenableBuilder(
                listenable: g,
                builder: (context, _) {
                  final chat = g.chat;
                  if (chat.isEmpty) {
                    return const Center(child: Text('No messages yet. Say hi!'));
                  }
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: chat.length,
                    itemBuilder: (context, i) {
                      final m = chat[chat.length - 1 - i];
                      final mine = m.uid == g.backend.uid;
                      final color = g.senderColor(m);
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
                          decoration: BoxDecoration(
                            color: color?.light ?? Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: color?.color ?? Colors.grey, width: 1.5),
                          ),
                          child: Column(
                            crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                            children: [
                              Text(
                                g.senderName(m),
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color?.dark),
                              ),
                              Text(m.text, style: const TextStyle(fontSize: 15)),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final q in quickChat)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ActionChip(label: Text(q), onPressed: _sending ? null : () => _send(q)),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        maxLength: ChatMessage.maxLength,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        decoration: const InputDecoration(
                          hintText: 'Message',
                          counterText: '',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton.filled(
                      tooltip: 'Send',
                      onPressed: _sending ? null : () => _send(_text.text),
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
