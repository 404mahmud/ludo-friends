/// Board geometry for Ludo.
///
/// Each token's position is stored as *progress* relative to its own colour:
///   -1          in base (yard), not yet on the board
///   0 .. 50     on the shared 52-square track (0 = the colour's start square)
///   51 .. 55    in the colour's private home column
///   56          home (finished)
library;

/// Seat colours in clockwise turn order, starting from the top-left yard:
/// green top left, red top right, blue bottom right, yellow bottom left.
enum PlayerColor { green, red, blue, yellow }

abstract final class Board {
  static const int trackLength = 52;
  static const int inBase = -1;
  static const int lastTrackProgress = 50;
  static const int homeProgress = 56;
  static const int tokensPerPlayer = 4;

  /// Eight safe squares: each start square, and the star eight squares
  /// further on. Tokens there cannot be captured.
  static const Set<int> safeSquares = {0, 8, 13, 21, 26, 34, 39, 47};

  static int startSquare(PlayerColor c) => c.index * 13;

  /// Absolute shared-track square for a token, or null when it is in base,
  /// in its home column, or home.
  static int? trackSquare(PlayerColor c, int progress) {
    if (progress < 0 || progress > lastTrackProgress) return null;
    return (startSquare(c) + progress) % trackLength;
  }

  static bool isSafe(int square) => safeSquares.contains(square);

  /// Progress a token would reach with [roll], or null if it cannot move.
  static int? target(int progress, int roll) {
    if (progress == inBase) return roll == 6 ? 0 : null;
    if (progress >= homeProgress) return null;
    final t = progress + roll;
    return t <= homeProgress ? t : null;
  }
}
