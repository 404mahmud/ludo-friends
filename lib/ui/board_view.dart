import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import '../game/game_controller.dart';
import 'board_layout.dart';
import 'board_painter.dart';
import 'token_view.dart';

/// The board with all tokens laid on top. Tokens sharing a square shrink and
/// fan out so each one can still be tapped.
class BoardView extends StatelessWidget {
  const BoardView({super.key, required this.game});

  final GameController game;

  static const _fan = [Offset(-0.22, -0.22), Offset(0.22, -0.22), Offset(-0.22, 0.22), Offset(0.22, 0.22)];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final side = box.biggest.shortestSide;
      final cell = side / BoardLayout.gridSize;
      final state = game.state;
      final movable = game.movableTokens;

      final placed = [
        for (final c in state.players.where((p) => !state.forfeited.contains(p)))
          for (var i = 0; i < Board.tokensPerPlayer; i++)
            (color: c, index: i, at: BoardLayout.positionOf(c, game.displayProgress(c, i), i)),
      ];
      final bySquare = <Offset, List<int>>{};
      for (var k = 0; k < placed.length; k++) {
        bySquare.putIfAbsent(placed[k].at, () => []).add(k);
      }

      Widget token(int k) {
        final t = placed[k];
        final group = bySquare[t.at]!;
        final crowded = group.length > 1;
        final size = cell * (crowded ? 0.55 : 0.8);
        final fan = crowded ? _fan[group.indexOf(k) % 4] : Offset.zero;
        final centre = (t.at + const Offset(0.5, 0.5) + fan) * cell;
        final canTap = t.color == state.currentPlayer && movable.contains(t.index);
        return AnimatedPositioned(
          key: ValueKey('${t.color.name}-${t.index}'),
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOut,
          left: centre.dx - size / 2,
          top: centre.dy - size / 2,
          width: size,
          height: size,
          child: TokenView(
            color: t.color,
            size: size,
            highlight: canTap,
            onTap: () => game.move(t.index),
          ),
        );
      }

      // Paint order: movable / moving tokens last so they sit on top.
      int rank(int k) {
        final t = placed[k];
        if (game.isMoving(t.color, t.index)) return 2;
        return t.color == state.currentPlayer && movable.contains(t.index) ? 1 : 0;
      }

      final order = [for (var k = 0; k < placed.length; k++) k]
        ..sort((a, b) => rank(a).compareTo(rank(b)));

      return Center(
        child: Container(
          width: side,
          height: side,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cell * 0.4),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: BoardPainter())),
              for (final k in order) token(k),
            ],
          ),
        ),
      );
    });
  }
}
