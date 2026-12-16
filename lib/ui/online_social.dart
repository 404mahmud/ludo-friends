import 'package:material_ui/material_ui.dart';

import '../game/room_social.dart';
import '../l10n/strings.dart';
import '../online/room.dart';
import 'palette.dart';
import 'stickers.dart';

/// Pick a sticker and send it to everyone in the room.
Future<void> pickSticker(BuildContext context, RoomSocial g) async {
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

/// Open the chat; messages count as read while it is open.
Future<void> openChat(BuildContext context, RoomSocial g) async {
  g
    ..chatOpen = true
    ..chatToast = null
    ..markChatRead();
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => ChatSheet(game: g),
  );
  g
    ..chatOpen = false
    ..markChatRead();
}

/// Chat (with an unread count) and sticker buttons for the app bar.
List<Widget> socialActions(BuildContext context, RoomSocial g) => [
      IconButton(
        tooltip: tr.chat,
        icon: ListenableBuilder(
          listenable: g,
          builder: (context, _) => Badge(
            isLabelVisible: g.unreadChat > 0,
            label: Text('${g.unreadChat}'),
            child: const Icon(Icons.chat_bubble_outline),
          ),
        ),
        onPressed: () => openChat(context, g),
      ),
      IconButton(
        tooltip: tr.sendSticker,
        icon: const Icon(Icons.add_reaction_outlined),
        onPressed: () => pickSticker(context, g),
      ),
    ];

/// A new chat message, shown briefly over the top of the board.
class ChatToast extends StatelessWidget {
  const ChatToast({super.key, required this.game, required this.message, required this.onTap});

  final RoomSocial game;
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


/// The chat: messages, quick phrases and a text box.
class ChatSheet extends StatefulWidget {
  const ChatSheet({super.key, required this.game});

  final RoomSocial game;

  @override
  State<ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<ChatSheet> {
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.couldNotSend)));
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
                    return Center(child: Text(tr.noMessages));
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
                  for (final q in tr.quickChat)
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
                        decoration: InputDecoration(
                          hintText: tr.message,
                          counterText: '',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton.filled(
                      tooltip: tr.send,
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
