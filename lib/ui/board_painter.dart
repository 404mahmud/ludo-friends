import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'board_layout.dart';
import 'palette.dart';

/// Paints the static board in the style of a classic printed Ludo board:
/// framed yards (their pictures are laid on top as widgets), lanes tinted
/// by the yard they run beside, ringed home columns, starred start squares,
/// arrows into each home column and a peacock-feather centrepiece.
///
/// [turns] rotates the whole board clockwise (so your colour can sit at the
/// bottom); the centrepiece is drawn upright regardless.
class BoardPainter extends CustomPainter {
  const BoardPainter({this.turns = 0});

  final int turns;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / BoardLayout.gridSize;
    Rect cell(double x, double y, [double w = 1, double h = 1]) => Rect.fromLTWH(x * c, y * c, w * c, h * c);

    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFDF7));

    final centre = size.center(Offset.zero);
    for (final color in PlayerColor.values) {
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate((color.index + turns) * pi / 2)
        ..translate(-centre.dx, -centre.dy);

      _yardFrame(canvas, cell(0, 0, 6, 6), c, color);
      for (final p in BoardLayout.seat0Lane) {
        _glowCell(canvas, cell(p.dx, p.dy), color);
      }
      for (final p in BoardLayout.seat0HomeColumn) {
        _homeCell(canvas, cell(p.dx, p.dy), c, color);
      }
      canvas.restore();
    }

    // Grid lines over every walkable cell, then the outer border.
    final line = Paint()
      ..color = const Color(0xFF3E2723).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, c * 0.035);
    for (final p in [
      ...BoardLayout.track,
      for (final color in PlayerColor.values) ...BoardLayout.homeColumn(color),
    ]) {
      canvas.drawRect(cell(p.dx, p.dy), line);
    }

    // Stars and arrows go on last so no neighbouring lane covers them.
    for (final color in PlayerColor.values) {
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate((color.index + turns) * pi / 2)
        ..translate(-centre.dx, -centre.dy);
      for (final s in [BoardLayout.seat0Start, BoardLayout.seat0Star]) {
        _star(canvas, cell(s.dx, s.dy).center, c * 0.42);
      }
      _entryArrow(canvas, c);
      canvas.restore();
    }

    _centrepiece(canvas, cell(6, 6, 3, 3), c);
    canvas.drawRect(
      (Offset.zero & size).deflate(c * 0.06),
      line
        ..color = const Color(0xFF3E2723)
        ..strokeWidth = c * 0.12,
    );
  }

  /// Layered colour bands around the yard's picture.
  void _yardFrame(Canvas canvas, Rect r, double c, PlayerColor color) {
    canvas.drawRect(r, Paint()..color = color.color);
    final band = r.deflate(c * 0.18);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.light, Colors.white, color.light],
        ).createShader(band),
    );
    final inner = r.deflate(c * 0.36);
    canvas.drawRect(inner, Paint()..color = color.dark);
    // The picture sits at r.deflate(0.45 c); this is shown if it's missing.
    canvas.drawRect(r.deflate(c * 0.45), Paint()..color = color.light);
  }

  /// A track square: white in the middle, glowing out to the lane colour.
  void _glowCell(Canvas canvas, Rect r, PlayerColor color) {
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white, Color.lerp(color.color, Colors.white, 0.35)!, color.color],
          stops: const [0.25, 0.7, 1],
        ).createShader(r.inflate(r.width * 0.12)),
    );
  }

  /// A home-column square: solid colour with a target of rings.
  void _homeCell(Canvas canvas, Rect r, double c, PlayerColor color) {
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(colors: [Color.lerp(color.color, Colors.white, 0.25)!, color.dark])
            .createShader(r.inflate(r.width * 0.2)),
    );
    final o = r.center;
    final rings = [
      (0.36, Colors.white),
      (0.29, const Color(0xFFE65100)),
      (0.22, Colors.white),
      (0.15, const Color(0xFFC62828)),
      (0.08, Colors.white),
    ];
    for (final (k, col) in rings) {
      canvas.drawCircle(o, c * k, Paint()..color = col);
    }
  }

  /// A five-point star with colourful facets, like a printed board's.
  void _star(Canvas canvas, Offset o, double radius) {
    const facets = [Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFF43A047), Color(0xFFFBC02D), Color(0xFF8E24AA)];
    final points = [
      for (var i = 0; i < 10; i++)
        o + Offset(cos(-pi / 2 + i * pi / 5), sin(-pi / 2 + i * pi / 5)) * (i.isEven ? radius : radius * 0.42),
    ];
    for (var i = 0; i < 10; i++) {
      final a = points[i];
      final b = points[(i + 1) % 10];
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, o.dy)
          ..lineTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..close(),
        Paint()..color = i.isEven ? facets[i ~/ 2] : Color.lerp(facets[i ~/ 2], Colors.black, 0.25)!,
      );
    }
    canvas.drawPath(
      Path()..addPolygon(points, true),
      Paint()
        ..color = const Color(0xFF263238)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.08,
    );
  }

  /// A curved arrow showing where seat 0 turns into its home column: up the
  /// left edge from (0,8), round, and into (1,7).
  void _entryArrow(Canvas canvas, double c) {
    final paint = Paint()
      ..color = const Color(0xFF212121)
      ..style = PaintingStyle.stroke
      ..strokeWidth = c * 0.07
      ..strokeCap = StrokeCap.round;
    final start = Offset(0.5 * c, 8.75 * c);
    final end = Offset(1.75 * c, 7.5 * c);
    canvas.drawPath(
      Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(0.15 * c, 8.1 * c, 0.2 * c, 7.5 * c, end.dx, end.dy),
      paint,
    );
    // Arrowhead pointing right, into the home column.
    final head = Path()
      ..moveTo(end.dx + 0.22 * c, end.dy)
      ..lineTo(end.dx - 0.08 * c, end.dy - 0.17 * c)
      ..lineTo(end.dx - 0.08 * c, end.dy + 0.17 * c)
      ..close();
    canvas.drawPath(head, Paint()..color = const Color(0xFF212121));
  }

  /// The centre: a framed peacock-feather design (drawn, not a photo).
  void _centrepiece(Canvas canvas, Rect r, double c) {
    canvas.drawRect(
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFDCEFD3), Color(0xFF7CB342), Color(0xFF33691E)],
          stops: [0.2, 0.75, 1],
        ).createShader(r),
    );
    final o = r.center;
    final s = r.width;

    // Feather barbs fanning out from the eye.
    final barb = Paint()
      ..color = const Color(0xFF1B5E20).withValues(alpha: 0.7)
      ..strokeWidth = max(1, c * 0.03);
    for (var i = 0; i < 28; i++) {
      final a = i * 2 * pi / 28;
      canvas.drawLine(o + Offset(cos(a), sin(a)) * s * 0.18, o + Offset(cos(a), sin(a)) * s * 0.47, barb);
    }

    // The eye: gold, bronze, teal and deep blue ovals.
    final eye = [
      (0.32, 0.38, const Color(0xFFC0A030)),
      (0.27, 0.32, const Color(0xFF8D6E2F)),
      (0.22, 0.26, const Color(0xFF00897B)),
      (0.15, 0.18, const Color(0xFF1A237E)),
      (0.07, 0.09, const Color(0xFF0D47A1)),
    ];
    for (final (w, h, col) in eye) {
      canvas.drawOval(Rect.fromCenter(center: o, width: s * w * 2, height: s * h * 2), Paint()..color = col);
    }
    canvas.drawOval(
      Rect.fromCenter(center: o - Offset(s * 0.03, s * 0.05), width: s * 0.06, height: s * 0.04),
      Paint()..color = Colors.white.withValues(alpha: 0.7),
    );

    canvas.drawRect(
      r,
      Paint()
        ..color = const Color(0xFF3E2723)
        ..style = PaintingStyle.stroke
        ..strokeWidth = c * 0.08,
    );
  }

  @override
  bool shouldRepaint(BoardPainter oldDelegate) => oldDelegate.turns != turns;
}
