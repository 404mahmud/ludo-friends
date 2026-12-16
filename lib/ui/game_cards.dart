import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import '../snakes/snakes_board.dart';
import 'home_widgets.dart';
import 'palette.dart';

/// A big card on the home screen for one game, with a little animated
/// picture of it, gently floating.
class GameCard extends StatefulWidget {
  const GameCard({
    super.key,
    required this.tag,
    required this.art,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.playLabel,
    required this.onTap,
    this.phase = 0,
  });

  final Object tag;
  final Widget art;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final String playLabel;
  final VoidCallback onTap;

  /// Offsets the floating so two cards don't bob in step.
  final double phase;

  @override
  State<GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<GameCard> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 3))
    ..repeat();

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _float,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, 4 * sin(2 * pi * (_float.value + widget.phase))),
        child: child,
      ),
      child: Pressable(
        onTap: widget.onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 168),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: widget.colors),
            border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 2),
            boxShadow: [BoxShadow(color: widget.colors.last.withValues(alpha: 0.5), blurRadius: 22, offset: const Offset(0, 10))],
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(width: 132, height: 132, child: Hero(tag: widget.tag, child: widget.art)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.title,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 6, offset: const Offset(0, 2))],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(widget.subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 13.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    AnimatedBuilder(
                      animation: _float,
                      builder: (context, child) => Transform.scale(
                        scale: 1 + 0.05 * sin(2 * pi * (_float.value * 2 + widget.phase)),
                        alignment: Alignment.centerLeft,
                        child: child,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6, offset: const Offset(0, 3))],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.play_arrow_rounded, color: widget.colors.last),
                            const SizedBox(width: 2),
                            Text(widget.playLabel, style: TextStyle(color: widget.colors.last, fontWeight: FontWeight.w900, fontSize: 16)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A little Ludo board with a token hopping out of each yard in turn.
class ClassicArt extends StatefulWidget {
  const ClassicArt({super.key});

  @override
  State<ClassicArt> createState() => _ClassicArtState();
}

class _ClassicArtState extends State<ClassicArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _ClassicPainter(_c.value)),
      );
}

class _ClassicPainter extends CustomPainter {
  _ClassicPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final u = s / 15;
    final board = RRect.fromRectAndRadius(Offset.zero & Size(s, s), Radius.circular(u * 1.2));
    canvas
      ..drawRRect(board.shift(Offset(0, u * 0.4)), Paint()..color = Colors.black.withValues(alpha: 0.3))
      ..save()
      ..clipRRect(board)
      ..drawRect(Offset.zero & Size(s, s), Paint()..color = Colors.white);
    // Yards, clockwise from the top left like the real board.
    const corners = [Offset(0, 0), Offset(9, 0), Offset(9, 9), Offset(0, 9)];
    for (var i = 0; i < 4; i++) {
      final c = PlayerColor.values[i];
      final o = corners[i] * u;
      canvas
        ..drawRect(Rect.fromLTWH(o.dx, o.dy, 6 * u, 6 * u), Paint()..color = c.color)
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx + u, o.dy + u, 4 * u, 4 * u), Radius.circular(u * 0.6)), Paint()..color = Colors.white);
    }
    // Home columns.
    final cols = [
      (PlayerColor.green, Rect.fromLTWH(u, 7 * u, 5 * u, u)),
      (PlayerColor.red, Rect.fromLTWH(7 * u, u, u, 5 * u)),
      (PlayerColor.blue, Rect.fromLTWH(9 * u, 7 * u, 5 * u, u)),
      (PlayerColor.yellow, Rect.fromLTWH(7 * u, 9 * u, u, 5 * u)),
    ];
    for (final (c, r) in cols) {
      canvas.drawRect(r, Paint()..color = c.color);
    }
    // Centre triangles.
    final m = Offset(7.5 * u, 7.5 * u);
    final tri = [
      (PlayerColor.green, Offset(6 * u, 6 * u), Offset(6 * u, 9 * u)),
      (PlayerColor.red, Offset(6 * u, 6 * u), Offset(9 * u, 6 * u)),
      (PlayerColor.blue, Offset(9 * u, 6 * u), Offset(9 * u, 9 * u)),
      (PlayerColor.yellow, Offset(6 * u, 9 * u), Offset(9 * u, 9 * u)),
    ];
    for (final (c, a, b) in tri) {
      canvas.drawPath(Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy)..lineTo(m.dx, m.dy)..close(), Paint()..color = c.color);
    }
    final grid = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..strokeWidth = u * 0.06;
    for (var i = 6; i <= 9; i++) {
      canvas
        ..drawLine(Offset(i * u, 0), Offset(i * u, 6 * u), grid)
        ..drawLine(Offset(i * u, 9 * u), Offset(i * u, 15 * u), grid)
        ..drawLine(Offset(0, i * u), Offset(6 * u, i * u), grid)
        ..drawLine(Offset(9 * u, i * u), Offset(15 * u, i * u), grid);
    }
    canvas.restore();
    // A token in each yard, hopping in turn.
    for (var i = 0; i < 4; i++) {
      final local = (t - i * 0.25) % 1.0;
      final hop = local < 0.25 ? sin(local / 0.25 * pi) : 0.0;
      final centre = corners[i] * u + Offset(3 * u, 3 * u) - Offset(0, hop * u * 2.2);
      drawToken(canvas, centre, u * 1.35, PlayerColor.values[i]);
    }
  }

  @override
  bool shouldRepaint(_ClassicPainter old) => old.t != t;
}

/// A little Snake Ludo board: a token climbs the ladder while the snake
/// wiggles.
class SnakesArt extends StatefulWidget {
  const SnakesArt({super.key});

  @override
  State<SnakesArt> createState() => _SnakesArtState();
}

class _SnakesArtState extends State<SnakesArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _SnakesArtPainter(_c.value)),
      );
}

class _SnakesArtPainter extends CustomPainter {
  _SnakesArtPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final u = s / 5;
    final board = RRect.fromRectAndRadius(Offset.zero & Size(s, s), Radius.circular(u * 0.3));
    canvas
      ..drawRRect(board.shift(Offset(0, u * 0.08)), Paint()..color = Colors.black.withValues(alpha: 0.3))
      ..save()
      ..clipRRect(board)
      ..drawRect(Offset.zero & Size(s, s), Paint()..color = const Color(0xFF101A4A));
    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 5; c++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(c * u, r * u, u, u).deflate(u * 0.04), Radius.circular(u * 0.08)),
          Paint()..color = SnakesBoardPainter.squareColors[(c + 2 * r) % 4],
        );
      }
    }
    canvas.restore();

    // Ladder on the right.
    final a = Offset(3.5 * u, 4.5 * u), b = Offset(3.5 * u, 0.6 * u);
    final rail = Paint()
      ..color = const Color(0xFF2B1B10)
      ..strokeWidth = u * 0.16
      ..strokeCap = StrokeCap.round;
    final wood = Paint()
      ..color = const Color(0xFFE0A35E)
      ..strokeWidth = u * 0.09
      ..strokeCap = StrokeCap.round;
    for (var y = 4.1; y > 0.7; y -= 0.55) {
      canvas
        ..drawLine(Offset(3.2 * u, y * u), Offset(3.8 * u, y * u), rail)
        ..drawLine(Offset(3.2 * u, y * u), Offset(3.8 * u, y * u), wood);
    }
    for (final x in [3.2, 3.8]) {
      canvas
        ..drawLine(Offset(x * u, a.dy), Offset(x * u, b.dy), rail..strokeWidth = u * 0.2)
        ..drawLine(Offset(x * u, a.dy), Offset(x * u, b.dy), wood..strokeWidth = u * 0.12);
    }

    // Wiggling snake down the left.
    final pts = [
      for (var i = 0; i <= 40; i++)
        Offset(
          1.4 * u + u * 0.55 * sin(i / 40 * 3 * pi + t * 2 * pi) * sin(pi * i / 40),
          0.6 * u + i / 40 * 3.8 * u,
        ),
    ];
    final w = u * 0.42;
    for (var i = pts.length - 1; i >= 0; i--) {
      canvas.drawCircle(pts[i], w * (1 - 0.7 * i / 40) / 2 + u * 0.04, Paint()..color = const Color(0xFF111111));
    }
    for (var i = pts.length - 1; i >= 0; i--) {
      final band = (i % 6);
      final color = band < 3 ? const Color(0xFFD32F2F) : band == 4 ? const Color(0xFFFFD54F) : const Color(0xFF151515);
      canvas.drawCircle(pts[i], w * (1 - 0.7 * i / 40) / 2, Paint()..color = color);
    }
    final head = pts.first;
    canvas
      ..drawOval(Rect.fromCenter(center: head, width: w * 1.5, height: w * 1.25), Paint()..color = const Color(0xFF111111))
      ..drawOval(Rect.fromCenter(center: head, width: w * 1.3, height: w * 1.05), Paint()..color = const Color(0xFFE64A19));
    for (final dx in [-0.25, 0.25]) {
      canvas
        ..drawCircle(head + Offset(dx * w, -w * 0.1), w * 0.17, Paint()..color = const Color(0xFFFFEB3B))
        ..drawCircle(head + Offset(dx * w, -w * 0.1), w * 0.08, Paint()..color = Colors.black);
    }

    // A token climbing the ladder, then resting at the top.
    final climb = (t / 0.7).clamp(0.0, 1.0);
    final ease = climb * climb * (3 - 2 * climb);
    final at = Offset.lerp(a - Offset(0, u * 0.3), b + Offset(0, u * 0.2), ease)!;
    final bob = climb < 1 ? sin(climb * 10 * pi).abs() * u * 0.12 : 0.0;
    drawToken(canvas, at - Offset(0, bob), u * 0.4, PlayerColor.red);
  }

  @override
  bool shouldRepaint(_SnakesArtPainter old) => old.t != t;
}

/// A round high-contrast token (black outline, white ring, glossy dome).
void drawToken(Canvas canvas, Offset c, double r, PlayerColor color) {
  canvas
    ..drawCircle(c + Offset(0, r * 0.25), r, Paint()..color = Colors.black.withValues(alpha: 0.3))
    ..drawCircle(c, r + r * 0.1, Paint()..color = const Color(0xFF101010))
    ..drawCircle(c, r, Paint()..color = Colors.white)
    ..drawCircle(
      c,
      r * 0.75,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          colors: [color.light, color.color, color.dark],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.75)),
    )
    ..drawOval(Rect.fromCenter(center: c + Offset(-r * 0.22, -r * 0.3), width: r * 0.5, height: r * 0.26), Paint()..color = Colors.white.withValues(alpha: 0.6));
}
