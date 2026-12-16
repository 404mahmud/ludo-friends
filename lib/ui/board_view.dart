import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import '../game/game_controller.dart';
import 'board_layout.dart';
import 'board_painter.dart';
import 'token_view.dart';

/// The board with the yard pictures and all tokens laid on top. Tokens
/// sharing a square shrink and fan out so each one can still be tapped.
///
/// [turns] turns the board clockwise in quarter turns (to bring your own
/// colour to the bottom). Only positions turn: pictures and token faces
/// stay upright.
class BoardView extends StatelessWidget {
  const BoardView({super.key, required this.game, this.turns = 0, this.overlay});

  final GameController game;
  final int turns;

  /// Drawn over the middle of the board (e.g. a sticker someone sent).
  final Widget? overlay;

  static const _fan = [Offset(-0.22, -0.22), Offset(0.22, -0.22), Offset(-0.22, 0.22), Offset(0.22, 0.22)];

  /// Picture shown in each colour's yard.
  static const yardPictures = {
    PlayerColor.green: 'assets/yards/green.png',
    PlayerColor.red: 'assets/yards/red.webp',
    PlayerColor.blue: 'assets/yards/blue.webp',
    PlayerColor.yellow: 'assets/yards/yellow.png',
  };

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
            (
              color: c,
              index: i,
              at: BoardLayout.rotate(BoardLayout.positionOf(c, game.displayProgress(c, i), i), turns),
            ),
      ];
      final bySquare = <Offset, List<int>>{};
      for (var k = 0; k < placed.length; k++) {
        bySquare.putIfAbsent(placed[k].at, () => []).add(k);
      }

      Widget token(int k) {
        final t = placed[k];
        final group = bySquare[t.at]!;
        final crowded = group.length > 1;
        final fan = crowded ? _fan[group.indexOf(k) % 4] : Offset.zero;
        final centre = (t.at + const Offset(0.5, 0.5) + fan) * cell;
        final canTap = t.color == state.currentPlayer && movable.contains(t.index);
        final moving = game.isMoving(t.color, t.index);
        final turn = !state.isOver && t.color == state.currentPlayer;

        // Movable and moving tokens stand up as tall pawns, their base on
        // the square; the rest lie flat as discs.
        final pawn = canTap || moving;
        final double w, h, left, top;
        if (pawn) {
          w = cell * (crowded ? 0.95 : 1.2);
          h = w * 1.45;
          left = centre.dx - w / 2;
          top = centre.dy + w * 0.25 - h * 0.9;
        } else {
          w = h = cell * (crowded ? 0.62 : 0.95);
          left = centre.dx - w / 2;
          top = centre.dy - h / 2;
        }
        return AnimatedPositioned(
          key: ValueKey('${t.color.name}-${t.index}'),
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOut,
          left: left,
          top: top,
          width: w,
          height: h,
          child: _Hop(
            at: t.at,
            height: cell * 0.45,
            child: TokenView(
              color: t.color,
              size: w,
              highlight: canTap,
              moving: moving,
              glow: turn,
              pawn: pawn,
              onTap: () => game.move(t.index),
            ),
          ),
        );
      }

      Widget yardPicture(PlayerColor c) {
        final yard = BoardLayout.rotateRect(BoardLayout.seat0Yard, c.index + turns);
        final r = Rect.fromLTWH(yard.left * cell, yard.top * cell, yard.width * cell, yard.height * cell)
            .deflate(cell * 0.45);
        return Positioned.fromRect(
          rect: r,
          child: Image.asset(
            yardPictures[c]!,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.4),
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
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
        ..sort((a, b) {
          final r = rank(a).compareTo(rank(b));
          return r != 0 ? r : placed[a].at.dy.compareTo(placed[b].at.dy);
        });

      return Center(
        child: Container(
          width: side,
          height: side,
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 5)),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: CustomPaint(painter: BoardPainter(turns: turns))),
              for (final c in PlayerColor.values) yardPicture(c),
              for (final k in order) token(k),
              if (overlay != null) Positioned.fill(child: IgnorePointer(child: Center(child: overlay))),
            ],
          ),
        ),
      );
    });
  }
}

/// Makes its child jump in an arc each time [at] changes.
class _Hop extends StatefulWidget {
  const _Hop({required this.at, required this.height, required this.child});

  final Offset at;
  final double height;
  final Widget child;

  @override
  State<_Hop> createState() => _HopState();
}

class _HopState extends State<_Hop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 140));

  @override
  void didUpdateWidget(_Hop old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final arc = _c.isAnimating ? sin(pi * _c.value) : 0.0;
          return Transform.translate(
            offset: Offset(0, -widget.height * arc),
            child: Transform.scale(scale: 1 + 0.12 * arc, child: child),
          );
        },
        child: widget.child,
      );
}
