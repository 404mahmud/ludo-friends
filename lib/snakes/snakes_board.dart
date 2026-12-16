import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'snakes_game.dart';

/// Where things are on a Snake Ludo board of a given size. Cells may be
/// taller than wide so the board fills a tall phone screen.
class SnakesGeometry {
  SnakesGeometry(this.size)
      : cw = size.width / 10,
        ch = size.height / 10;

  final Size size;
  final double cw;
  final double ch;

  double get cell => min(cw, ch);

  Rect rectOf(int n) {
    final (c, r) = SnakesBoard.cell(n);
    return Rect.fromLTWH(c * cw, r * ch, cw, ch);
  }

  Offset centre(int n) => rectOf(n).center;

  /// The snake's body from head to tail, as points along a wavy line.
  List<Offset> snake(int head) {
    final tail = SnakesBoard.snakes[head]!;
    final a = centre(head) + Offset(0, -ch * 0.05);
    final b = centre(tail) + Offset(0, ch * 0.12);
    final d = b - a;
    final len = d.distance;
    final n = Offset(-d.dy / len, d.dx / len);
    final waves = max(1.0, (len / (cell * 2.4)).roundToDouble());
    final amp = cell * 0.42 * (head.isEven ? 1 : -1);
    return [
      for (var i = 0; i <= 80; i++)
        () {
          final t = i / 80;
          // Calm at the head and tail, wiggly in the middle.
          final env = sin(pi * t);
          return a + d * t + n * (amp * env * sin(t * waves * 2 * pi));
        }(),
    ];
  }

  /// A point [t] (0 head .. 1 tail) along a snake's body.
  Offset alongSnake(int head, double t) {
    final pts = snake(head);
    final f = t.clamp(0.0, 1.0) * (pts.length - 1);
    final i = f.floor().clamp(0, pts.length - 2);
    return Offset.lerp(pts[i], pts[i + 1], f - i)!;
  }
}

/// Paints the board in the style of a printed Snakes & Ladders board:
/// bright red, blue, yellow and green squares on a dark grid, big white
/// numbers with a black outline, wooden ladders and banded snakes.
class SnakesBoardPainter extends CustomPainter {
  SnakesBoardPainter();

  static const squareColors = [
    Color(0xFFE53935), // red
    Color(0xFF1E88E5), // blue
    Color(0xFFFDD835), // yellow
    Color(0xFF43A047), // green
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final g = SnakesGeometry(size);
    _squares(canvas, g);
    for (final e in SnakesBoard.ladders.entries) {
      _ladder(canvas, g, e.key, e.value);
    }
    for (final head in SnakesBoard.snakes.keys) {
      _snake(canvas, g, head);
    }
    // Numbers last, on top of snakes and ladders, so every one is readable.
    _numbers(canvas, g);
  }

  void _squares(Canvas canvas, SnakesGeometry g) {
    final rect = Offset.zero & g.size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF101A4A));
    final gap = max(1.2, g.cell * 0.035);
    for (var n = 1; n <= SnakesBoard.last; n++) {
      final (c, r) = SnakesBoard.cell(n);
      final color = squareColors[(c + 2 * r) % 4];
      final cellRect = g.rectOf(n).deflate(gap);
      final rr = RRect.fromRectAndRadius(cellRect, Radius.circular(g.cell * 0.08));
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(color, Colors.white, 0.18)!, color, Color.lerp(color, Colors.black, 0.18)!],
          ).createShader(cellRect),
      );
    }
  }

  void _numbers(Canvas canvas, SnakesGeometry g) {
    final gap = max(1.2, g.cell * 0.035);
    final fontSize = g.cell * 0.46;
    for (var n = 1; n <= SnakesBoard.last; n++) {
      final cellRect = g.rectOf(n).deflate(gap);
      // Big white number with a thick black outline, readable on any colour.
      final text = '$n';
      final style = TextStyle(fontSize: fontSize, fontWeight: FontWeight.w900, height: 1, letterSpacing: -0.5);
      final outline = TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = fontSize * 0.16
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFF0B0B0B),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final fill = TextPainter(
        text: TextSpan(text: text, style: style.copyWith(color: Colors.white)),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = cellRect.center - Offset(fill.width / 2, fill.height / 2);
      outline.paint(canvas, at);
      fill.paint(canvas, at);
    }
  }

  void _ladder(Canvas canvas, SnakesGeometry g, int foot, int top) {
    final a = g.centre(foot);
    final b = g.centre(top);
    final d = b - a;
    final len = d.distance;
    final u = d / len;
    final n = Offset(-u.dy, u.dx);
    final half = g.cell * 0.24;
    final rail = g.cell * 0.085;
    final a1 = a + n * half - u * g.cell * 0.12, b1 = b + n * half + u * g.cell * 0.12;
    final a2 = a - n * half - u * g.cell * 0.12, b2 = b - n * half + u * g.cell * 0.12;

    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.4)
      ..strokeWidth = rail * 1.6
      ..strokeCap = StrokeCap.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, rail * 0.6);
    final off = Offset(rail * 0.5, rail * 0.8);
    canvas
      ..drawLine(a1 + off, b1 + off, shadow)
      ..drawLine(a2 + off, b2 + off, shadow);

    final outline = Paint()
      ..color = const Color(0xFF2B1B10)
      ..strokeWidth = rail * 0.75
      ..strokeCap = StrokeCap.round;
    final wood = Paint()
      ..color = const Color(0xFFC98A4B)
      ..strokeWidth = rail * 0.5
      ..strokeCap = StrokeCap.round;
    // Rungs first, so the rails sit on top.
    final rungs = max(2, (len / (g.cell * 0.42)).floor());
    for (var i = 1; i < rungs; i++) {
      final t = i / rungs;
      final p1 = Offset.lerp(a1, b1, t)!, p2 = Offset.lerp(a2, b2, t)!;
      canvas
        ..drawLine(p1, p2, outline)
        ..drawLine(p1, p2, wood);
    }
    final railOutline = Paint()
      ..color = const Color(0xFF2B1B10)
      ..strokeWidth = rail * 1.25
      ..strokeCap = StrokeCap.round;
    final railWood = Paint()
      ..color = const Color(0xFFE0A35E)
      ..strokeWidth = rail * 0.8
      ..strokeCap = StrokeCap.round;
    final shine = Paint()
      ..color = const Color(0xFFFFE0B2)
      ..strokeWidth = rail * 0.22
      ..strokeCap = StrokeCap.round;
    for (final (p, q) in [(a1, b1), (a2, b2)]) {
      canvas
        ..drawLine(p, q, railOutline)
        ..drawLine(p, q, railWood)
        ..drawLine(p - n * rail * 0.15, q - n * rail * 0.15, shine);
    }
  }

  void _snake(Canvas canvas, SnakesGeometry g, int head) {
    final pts = g.snake(head);
    final w = g.cell * 0.28;
    double widthAt(double t) => w * (1.0 - 0.75 * t); // thick neck, thin tail

    // Shadow.
    final shadow = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      shadow.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      shadow.shift(Offset(w * 0.25, w * 0.35)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.8
        ..strokeCap = StrokeCap.round
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.25),
    );

    // Body: overlapping discs from tail to head, in red / yellow / black
    // bands, with a dark outline drawn underneath first.
    final dense = <(Offset, double)>[];
    for (var i = 0; i < pts.length - 1; i++) {
      for (var k = 0; k < 4; k++) {
        final t = (i + k / 4) / (pts.length - 1);
        dense.add((Offset.lerp(pts[i], pts[i + 1], k / 4)!, t));
      }
    }
    dense.add((pts.last, 1.0));
    final ink = Paint()..color = const Color(0xFF111111);
    for (final (p, t) in dense.reversed) {
      canvas.drawCircle(p, widthAt(t) / 2 + w * 0.07, ink);
    }
    var travelled = 0.0;
    Offset? prev;
    final bands = <(Offset, double, Color)>[];
    for (final (p, t) in dense) {
      if (prev != null) travelled += (p - prev).distance;
      prev = p;
      final phase = (travelled / (w * 1.25)) % 1.0;
      final color = phase < 0.5
          ? const Color(0xFFD32F2F)
          : phase < 0.62
              ? const Color(0xFF151515)
              : phase < 0.88
                  ? const Color(0xFFFFD54F)
                  : const Color(0xFF151515);
      bands.add((p, t, color));
    }
    for (final (p, t, color) in bands.reversed) {
      canvas.drawCircle(p, widthAt(t) / 2, Paint()..color = color);
    }
    // A soft highlight along the back.
    for (final (p, t, _) in bands.reversed) {
      final r = widthAt(t) / 2;
      canvas.drawCircle(p - Offset(r * 0.3, r * 0.35), r * 0.32, Paint()..color = Colors.white.withValues(alpha: 0.18));
    }

    _snakeHead(canvas, pts[0], pts[3], w);
  }

  void _snakeHead(Canvas canvas, Offset at, Offset neck, double w) {
    final dir = at - neck;
    final angle = atan2(dir.dy, dir.dx);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle);
    final hl = w * 1.25, hw = w * 1.0;
    // Forked tongue.
    final tongue = Paint()
      ..color = const Color(0xFFE53935)
      ..strokeWidth = w * 0.1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas
      ..drawLine(Offset(hl * 0.5, 0), Offset(hl * 0.95, 0), tongue)
      ..drawLine(Offset(hl * 0.95, 0), Offset(hl * 1.12, -w * 0.14), tongue)
      ..drawLine(Offset(hl * 0.95, 0), Offset(hl * 1.12, w * 0.14), tongue);
    final head = Rect.fromCenter(center: Offset(hl * 0.08, 0), width: hl, height: hw);
    canvas
      ..drawOval(head.inflate(w * 0.08), Paint()..color = const Color(0xFF111111))
      ..drawOval(
        head,
        Paint()
          ..shader = ui.Gradient.radial(
            head.center - Offset(0, hw * 0.2),
            hl * 0.7,
            [const Color(0xFFFF7043), const Color(0xFFC62828)],
          ),
      );
    // Eyes.
    for (final s in [-1.0, 1.0]) {
      final e = Offset(hl * 0.2, s * hw * 0.26);
      canvas
        ..drawCircle(e, w * 0.17, Paint()..color = const Color(0xFFFFEB3B))
        ..drawCircle(e + Offset(w * 0.03, 0), w * 0.08, Paint()..color = Colors.black);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SnakesBoardPainter oldDelegate) => false;
}
