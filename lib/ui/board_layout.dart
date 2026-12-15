import 'dart:ui';

import '../engine/engine.dart';

/// Maps engine positions to places on a 15 x 15 grid.
///
/// Positions are cell indices (x = column, y = row, top-left is 0,0); add 0.5
/// to get a cell's centre. Red's yard is top-left and colours go clockwise, so
/// each colour's layout is red's rotated by a quarter turn per seat.
abstract final class BoardLayout {
  static const int gridSize = 15;

  /// Red's quarter of the shared track: absolute squares 0-12.
  static const List<Offset> _redTrack = [
    Offset(1, 6), Offset(2, 6), Offset(3, 6), Offset(4, 6), Offset(5, 6),
    Offset(6, 5), Offset(6, 4), Offset(6, 3), Offset(6, 2), Offset(6, 1), Offset(6, 0),
    Offset(7, 0), Offset(8, 0),
  ];

  /// Red's home column: progress 51-55.
  static const List<Offset> _redHomeColumn = [
    Offset(1, 7), Offset(2, 7), Offset(3, 7), Offset(4, 7), Offset(5, 7),
  ];

  /// Token spots inside red's yard (tokens still in base).
  static const List<Offset> redYardSpots = [
    Offset(1.5, 1.5), Offset(3.5, 1.5), Offset(1.5, 3.5), Offset(3.5, 3.5),
  ];

  /// Where finished red tokens sit: the left triangle of the centre.
  static const Offset _redHome = Offset(6.05, 7);

  /// Star square in red's quarter (absolute square 8).
  static const Offset redStar = Offset(6, 2);

  /// Rotate a position a quarter turn clockwise around the board centre,
  /// [turns] times.
  static Offset rotate(Offset p, int turns) {
    var o = p;
    for (var i = 0; i < turns % 4; i++) {
      o = Offset(gridSize - 1 - o.dy, o.dx);
    }
    return o;
  }

  /// All 52 shared-track cells, indexed by absolute square.
  static final List<Offset> track = [
    for (var t = 0; t < 4; t++)
      for (final p in _redTrack) rotate(p, t),
  ];

  static List<Offset> homeColumn(PlayerColor c) =>
      [for (final p in _redHomeColumn) rotate(p, c.index)];

  /// Where token [tokenIndex] of colour [c] with [progress] is drawn.
  static Offset positionOf(PlayerColor c, int progress, int tokenIndex) {
    if (progress == Board.inBase) return rotate(redYardSpots[tokenIndex], c.index);
    final square = Board.trackSquare(c, progress);
    if (square != null) return track[square];
    if (progress < Board.homeProgress) {
      return rotate(_redHomeColumn[progress - Board.lastTrackProgress - 1], c.index);
    }
    return rotate(_redHome, c.index);
  }
}
