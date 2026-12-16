import 'dart:ui';

import '../engine/engine.dart';

/// Maps engine positions to places on a 15 x 15 grid.
///
/// Positions are cell indices (x = column, y = row, top-left is 0,0); add 0.5
/// to get a cell's centre. Seat 0 (green) has the top-left yard and seats go
/// clockwise, so each seat's layout is seat 0's rotated a quarter turn per
/// seat. Everything below is written for seat 0.
abstract final class BoardLayout {
  static const int gridSize = 15;

  /// Seat 0's quarter of the shared track: absolute squares 0-12.
  static const List<Offset> _seat0Track = [
    Offset(1, 6), Offset(2, 6), Offset(3, 6), Offset(4, 6), Offset(5, 6),
    Offset(6, 5), Offset(6, 4), Offset(6, 3), Offset(6, 2), Offset(6, 1), Offset(6, 0),
    Offset(7, 0), Offset(8, 0),
  ];

  /// Track cells tinted with seat 0's colour: the lanes running beside its
  /// yard, and the end cells that lead round into the next arm.
  static const List<Offset> seat0Lane = [
    Offset(1, 6), Offset(2, 6), Offset(3, 6), Offset(4, 6), Offset(5, 6),
    Offset(6, 5), Offset(6, 4), Offset(6, 3), Offset(6, 2), Offset(6, 1), Offset(6, 0),
    Offset(7, 0), Offset(8, 0),
  ];

  /// Seat 0's home column: progress 51-55.
  static const List<Offset> seat0HomeColumn = [
    Offset(1, 7), Offset(2, 7), Offset(3, 7), Offset(4, 7), Offset(5, 7),
  ];

  /// Seat 0's start square, marked with a star.
  static const Offset seat0Start = Offset(1, 6);

  /// The safe star eight squares after seat 0's start (absolute square 8).
  static const Offset seat0Star = Offset(6, 2);

  /// Token spots for tokens still in base: the four corners of the yard
  /// picture, so the picture itself stays visible.
  static const List<Offset> seat0YardSpots = [
    Offset(0.6, 0.6), Offset(4.4, 0.6), Offset(0.6, 4.4), Offset(4.4, 4.4),
  ];

  /// Seat 0's yard (top-left 6 x 6 cells).
  static const Rect seat0Yard = Rect.fromLTWH(0, 0, 6, 6);

  /// Where finished seat-0 tokens sit: the left edge of the centre square.
  static const Offset _seat0Home = Offset(6.1, 7);

  /// Rotate a position a quarter turn clockwise around the board centre,
  /// [turns] times.
  static Offset rotate(Offset p, int turns) {
    var o = p;
    for (var i = 0; i < turns % 4; i++) {
      o = Offset(gridSize - 1 - o.dy, o.dx);
    }
    return o;
  }

  /// Rotate a rectangle of whole cells (e.g. a yard) [turns] quarter turns.
  static Rect rotateRect(Rect r, int turns) {
    final a = rotate(r.topLeft, turns);
    final b = rotate(r.bottomRight - const Offset(1, 1), turns);
    return Rect.fromPoints(
      Offset(a.dx < b.dx ? a.dx : b.dx, a.dy < b.dy ? a.dy : b.dy),
      Offset((a.dx > b.dx ? a.dx : b.dx) + 1, (a.dy > b.dy ? a.dy : b.dy) + 1),
    );
  }

  /// All 52 shared-track cells, indexed by absolute square.
  static final List<Offset> track = [
    for (var t = 0; t < 4; t++)
      for (final p in _seat0Track) rotate(p, t),
  ];

  static List<Offset> homeColumn(PlayerColor c) =>
      [for (final p in seat0HomeColumn) rotate(p, c.index)];

  /// Where token [tokenIndex] of colour [c] with [progress] is drawn.
  static Offset positionOf(PlayerColor c, int progress, int tokenIndex) {
    if (progress == Board.inBase) return rotate(seat0YardSpots[tokenIndex], c.index);
    final square = Board.trackSquare(c, progress);
    if (square != null) return track[square];
    if (progress < Board.homeProgress) {
      return rotate(seat0HomeColumn[progress - Board.lastTrackProgress - 1], c.index);
    }
    return rotate(_seat0Home, c.index);
  }
}
