import 'package:material_ui/material_ui.dart';

/// A reaction sticker: a short Bangla meme-style line with an emoji, drawn
/// as a die-cut sticker. Original designs; only the [id] is sent online.
class Sticker {
  const Sticker(this.id, this.text, this.emoji, this.from, this.to);

  final String id;
  final String text;
  final String emoji;
  final Color from;
  final Color to;
}

const stickers = [
  Sticker('obostha', 'কি একটা অবস্থা!', '😵', Color(0xFFFF7043), Color(0xFFD81B60)),
  Sticker('khaisi', 'খাইয়া দিলাম!', '😈', Color(0xFFE53935), Color(0xFF6A1B9A)),
  Sticker('chokka', 'আবার ছক্কা!', '🎲', Color(0xFF43A047), Color(0xFF00897B)),
  Sticker('mojaloss', 'মজা লস!', '😒', Color(0xFF8D6E63), Color(0xFF4E342E)),
  Sticker('omago', 'ও মা গো!', '😱', Color(0xFFFFB300), Color(0xFFF4511E)),
  Sticker('kanna', 'কান্না পাইতেছে', '😭', Color(0xFF42A5F5), Color(0xFF3949AB)),
  Sticker('mama', 'মামা, এইটা কি হইল?', '🤔', Color(0xFF26C6DA), Color(0xFF00838F)),
  Sticker('jitbo', 'আমিই জিতবো', '💪', Color(0xFF7E57C2), Color(0xFF283593)),
  Sticker('dhoirjo', 'ধৈর্য ধরো ভাই', '🙏', Color(0xFF9CCC65), Color(0xFF558B2F)),
  Sticker('thikache', 'ঠিক আছে, ঠিক আছে', '👌', Color(0xFF29B6F6), Color(0xFF0277BD)),
  Sticker('valo', 'জোস খেলছো!', '👏', Color(0xFFFFCA28), Color(0xFFEF6C00)),
  Sticker('hayhay', 'হায় হায়!', '🤦', Color(0xFFEC407A), Color(0xFFAD1457)),
];

Sticker? stickerById(String id) {
  for (final s in stickers) {
    if (s.id == id) return s;
  }
  return null;
}

/// Draws a sticker; anything that isn't a known sticker id (e.g. a plain
/// emoji from an older version) is shown as large text.
class StickerView extends StatelessWidget {
  const StickerView({super.key, required this.id, this.width = 160});

  final String id;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = stickerById(id);
    if (s == null) return Text(id, style: TextStyle(fontSize: width * 0.4));
    final k = width / 160;
    return Transform.rotate(
      angle: -0.06,
      child: Container(
        width: width,
        padding: EdgeInsets.fromLTRB(10 * k, 6 * k, 10 * k, 10 * k),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [s.from, s.to]),
          borderRadius: BorderRadius.circular(22 * k),
          border: Border.all(color: Colors.white, width: 5 * k),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 10 * k, offset: Offset(0, 4 * k)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s.emoji, style: TextStyle(fontSize: 44 * k)),
            Text(
              s.text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 19 * k,
                fontWeight: FontWeight.w900,
                height: 1.15,
                shadows: [Shadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 3 * k, offset: Offset(0, 1.5 * k))],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A sticker that pops out of the middle of the board: it grows from tiny
/// to large, settles, then fades away. [label] (who sent it) sits beneath.
class StickerPopup extends StatelessWidget {
  const StickerPopup({super.key, required this.id, required this.label, required this.duration});

  final String id;
  final String label;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      builder: (context, t, child) {
        // 0-25%: grow from 20% to 115%; 25-35%: settle to 100%; last 30%: fade.
        final double scale;
        if (t < 0.25) {
          scale = 0.2 + 0.95 * Curves.easeOut.transform(t / 0.25);
        } else if (t < 0.35) {
          scale = 1.15 - 0.15 * ((t - 0.25) / 0.1);
        } else {
          scale = 1.0 + 0.08 * ((t - 0.35) / 0.65);
        }
        final opacity = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3).clamp(0.0, 1.0);
        return Opacity(opacity: opacity, child: Transform.scale(scale: scale, child: child));
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StickerView(id: id),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(12)),
            child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
