import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'board_layout.dart';
import 'palette.dart';

/// Paints the static board: yards, track, home columns, stars and centre.
class BoardPainter extends CustomPainter {
  const BoardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / BoardLayout.gridSize;
    Rect cell(double x, double y, [double w = 1, double h = 1]) =>
        Rect.fromLTWH(x * c, y * c, w * c, h * c);

    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    // Draw red's quarter, then rotate the canvas a quarter turn per colour.
    final centre = size.center(Offset.zero);
    for (final color in PlayerColor.values) {
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate(color.index * pi / 2)
        ..translate(-centre.dx, -centre.dy);

      final fill = Paint()..color = color.color;

      // Yard with a white inner court and four token spots.
      canvas.drawRect(cell(0, 0, 6, 6), fill);
      canvas.drawRRect(
        RRect.fromRectAndRadius(cell(0.75, 0.75, 4.5, 4.5), Radius.circular(c * 0.7)),
        Paint()..color = Colors.white,
      );
      for (final spot in BoardLayout.redYardSpots) {
        final o = Offset((spot.dx + 0.5) * c, (spot.dy + 0.5) * c);
        canvas.drawCircle(o, c * 0.55, Paint()..color = color.light);
        canvas.drawCircle(
          o,
          c * 0.55,
          Paint()
            ..color = color.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = c * 0.08,
        );
      }

      // Start square and home column.
      canvas.drawRect(cell(1, 6), fill);
      for (var x = 1; x <= 5; x++) {
        canvas.drawRect(cell(x.toDouble(), 7), fill);
      }
      _drawStar(
        canvas,
        Offset((BoardLayout.redStar.dx + 0.5) * c, (BoardLayout.redStar.dy + 0.5) * c),
        c * 0.34,
      );

      // Centre triangle leading home.
      canvas.drawPath(
        Path()
          ..moveTo(6 * c, 6 * c)
          ..lineTo(6 * c, 9 * c)
          ..lineTo(7.5 * c, 7.5 * c)
          ..close(),
        fill,
      );

      canvas.restore();
    }

    // Grid lines over every walkable cell.
    final line = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, c * 0.03);
    for (final p in [
      ...BoardLayout.track,
      for (final color in PlayerColor.values) ...BoardLayout.homeColumn(color),
    ]) {
      canvas.drawRect(cell(p.dx, p.dy), line);
    }
    canvas.drawRect(cell(6, 6, 3, 3), line);
    canvas.drawRect(Offset.zero & size, line..strokeWidth = c * 0.08);
  }

  void _drawStar(Canvas canvas, Offset centre, double radius) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final p = centre + Offset(cos(a) * r, sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = Colors.grey.shade300);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.grey.shade600
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.12,
    );
  }

  @override
  bool shouldRepaint(BoardPainter oldDelegate) => false;
}
