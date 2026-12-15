import 'board.dart';
import 'game_state.dart';

/// A simple, sensible move picker, used to play for someone who is away.
/// In order of preference: capture, get a token home, bring a token out,
/// reach the home column, land on a safe square, otherwise advance the
/// token that is furthest along.
abstract final class Bot {
  static int chooseMove(GameState state) {
    final moves = state.legalMoves();
    if (moves.isEmpty) throw StateError('No legal moves');
    final me = state.currentPlayer;
    final mine = state.tokens[me]!;
    final roll = state.lastRoll!;

    int score(int i) {
      final from = mine[i];
      final to = Board.target(from, roll)!;
      final square = Board.trackSquare(me, to);
      var s = from < 0 ? 0 : from; // otherwise, prefer the leading token

      if (square != null && !Board.isSafe(square)) {
        final captures = state.players.where((p) => p != me).any(
              (p) => state.tokens[p]!.any((q) => Board.trackSquare(p, q) == square),
            );
        if (captures) s += 1000;
      }
      if (to == Board.homeProgress) s += 800;
      if (from == Board.inBase) s += 600;
      if (from <= Board.lastTrackProgress && to > Board.lastTrackProgress) s += 400;
      if (square != null && Board.isSafe(square)) s += 100;
      return s;
    }

    var best = moves.first;
    for (final i in moves.skip(1)) {
      if (score(i) > score(best)) best = i;
    }
    return best;
  }
}
