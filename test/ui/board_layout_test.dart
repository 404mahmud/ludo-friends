import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/ui/board_layout.dart';

void main() {
  test('track has 52 distinct cells on the grid', () {
    expect(BoardLayout.track.length, Board.trackLength);
    expect(BoardLayout.track.toSet().length, Board.trackLength);
    for (final p in BoardLayout.track) {
      expect(p.dx, inInclusiveRange(0, 14));
      expect(p.dy, inInclusiveRange(0, 14));
    }
  });

  test('each step along the track moves to a neighbouring cell', () {
    for (var i = 0; i < Board.trackLength; i++) {
      final a = BoardLayout.track[i];
      final b = BoardLayout.track[(i + 1) % Board.trackLength];
      final step = max((a.dx - b.dx).abs(), (a.dy - b.dy).abs());
      expect(step, 1, reason: 'square $i -> ${i + 1}');
    }
  });

  test('start squares sit next to each yard', () {
    expect(BoardLayout.positionOf(PlayerColor.green, 0, 0), const Offset(1, 6));
    expect(BoardLayout.positionOf(PlayerColor.red, 0, 0), const Offset(8, 1));
    expect(BoardLayout.positionOf(PlayerColor.blue, 0, 0), const Offset(13, 8));
    expect(BoardLayout.positionOf(PlayerColor.yellow, 0, 0), const Offset(6, 13));
  });

  test('home columns lead from the last track square towards the centre', () {
    for (final c in PlayerColor.values) {
      final column = BoardLayout.homeColumn(c);
      expect(column.toSet().intersection(BoardLayout.track.toSet()), isEmpty);
      final last = BoardLayout.positionOf(c, Board.lastTrackProgress, 0);
      final first = BoardLayout.positionOf(c, Board.lastTrackProgress + 1, 0);
      expect(max((last.dx - first.dx).abs(), (last.dy - first.dy).abs()), 1, reason: c.name);
    }
  });

  test('yard spots are distinct per token', () {
    for (final c in PlayerColor.values) {
      final spots = {for (var i = 0; i < 4; i++) BoardLayout.positionOf(c, Board.inBase, i)};
      expect(spots.length, 4);
    }
  });
}

double max(double a, double b) => a > b ? a : b;
