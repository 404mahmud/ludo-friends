import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'palette.dart';

/// A playing piece with a little face: a glossy dome on a rim, two eyes that
/// blink now and then. It bounces and glows when it can be moved, and grins
/// while it is moving.
class TokenView extends StatefulWidget {
  const TokenView({
    super.key,
    required this.color,
    required this.size,
    this.highlight = false,
    this.moving = false,
    this.glow = false,
    this.pawn = false,
    this.onTap,
  });

  final PlayerColor color;
  final double size;

  /// Can be moved now: bounces, and taps go to [onTap].
  final bool highlight;
  final bool moving;

  /// It's this colour's turn: a soft pulsing halo.
  final bool glow;

  /// Drawn as a tall 3D pawn that stands out from the board. Fills the
  /// space it is given (taller than wide) instead of [size].
  final bool pawn;
  final VoidCallback? onTap;

  @override
  State<TokenView> createState() => _TokenViewState();
}

class _TokenViewState extends State<TokenView> with TickerProviderStateMixin {
  static final _rng = Random();

  late final AnimationController _bounce =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final AnimationController _blink =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
  Timer? _blinkTimer;

  @override
  void initState() {
    super.initState();
    _sync();
    _scheduleBlink();
  }

  @override
  void didUpdateWidget(TokenView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.highlight || widget.glow) {
      if (!_bounce.isAnimating) _bounce.repeat(reverse: true);
    } else {
      _bounce
        ..stop()
        ..value = 0;
    }
  }

  void _scheduleBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 1800 + _rng.nextInt(3500)), () async {
      if (!mounted) return;
      await _blink.forward();
      if (!mounted) return;
      await _blink.reverse();
      if (mounted) _scheduleBlink();
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _bounce.dispose();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.highlight ? widget.onTap : null,
      child: AnimatedBuilder(
        animation: Listenable.merge([_bounce, _blink]),
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_bounce.value);
          final lift = widget.highlight ? t : (widget.moving ? 0.6 : 0.0);
          if (widget.pawn) {
            return CustomPaint(
              size: Size.infinite,
              painter: _PawnPainter(
                color: widget.color,
                lift: lift,
                glow: widget.highlight ? 0.5 + 0.5 * t : 0.3,
                blink: _blink.value,
                happy: widget.moving,
              ),
            );
          }
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _TokenPainter(
              color: widget.color,
              lift: lift,
              glow: widget.highlight ? 0.5 + 0.5 * t : (widget.glow ? 0.35 + 0.45 * t : 0),
              blink: _blink.value,
              happy: widget.moving,
            ),
          );
        },
      ),
    );
  }
}

/// Eyes (or happy ^ ^ arcs) and a smile, centred on [o] with scale [r].
void _drawFace(Canvas canvas, Offset o, double r, {required double blink, required bool happy}) {
  final ink = Paint()
    ..color = const Color(0xFF212121)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (final dx in [-r * 0.3, r * 0.3]) {
    final eye = Offset(o.dx + dx, o.dy - r * 0.02);
    if (happy) {
      canvas.drawPath(
        Path()
          ..moveTo(eye.dx - r * 0.14, eye.dy + r * 0.05)
          ..quadraticBezierTo(eye.dx, eye.dy - r * 0.16, eye.dx + r * 0.14, eye.dy + r * 0.05),
        ink..strokeWidth = r * 0.08,
      );
      continue;
    }
    final open = 1 - blink;
    canvas.drawOval(
      Rect.fromCenter(center: eye, width: r * 0.3, height: max(r * 0.04, r * 0.36 * open)),
      Paint()..color = Colors.white,
    );
    if (open > 0.3) {
      canvas.drawCircle(eye + Offset(0, r * 0.04), r * 0.09 * open, Paint()..color = const Color(0xFF212121));
    }
  }
  canvas.drawPath(
    Path()
      ..moveTo(o.dx - r * 0.2, o.dy + r * 0.3)
      ..quadraticBezierTo(o.dx, o.dy + (happy ? 0.58 : 0.45) * r, o.dx + r * 0.2, o.dy + r * 0.3),
    ink..strokeWidth = r * 0.07,
  );
}

/// A standing 3D pawn: a rounded base, a flared body, a collar and a
/// glossy head with a face, all shaded as if lit from the top left.
class _PawnPainter extends CustomPainter {
  _PawnPainter({required this.color, required this.lift, required this.glow, required this.blink, required this.happy});

  final PlayerColor color;
  final double lift;
  final double glow;
  final double blink;
  final bool happy;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final floor = h * 0.9;

    // Glow pool on the board under the pawn.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, floor), width: w * (0.95 + 0.25 * glow), height: w * (0.36 + 0.1 * glow)),
      Paint()
        ..color = color.color.withValues(alpha: 0.55 * glow)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.08),
    );
    // Shadow: shrinks as the pawn jumps.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, floor), width: w * (0.75 - 0.2 * lift), height: w * 0.2),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45 - 0.2 * lift)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.04),
    );

    canvas.save();
    canvas.translate(0, -h * 0.12 * lift);

    Shader side(Rect r) => LinearGradient(
          colors: [color.dark, Color.lerp(color.color, Colors.white, 0.45)!, color.color, color.dark],
          stops: const [0.0, 0.32, 0.6, 1.0],
        ).createShader(r);

    // Base: a short cylinder.
    final baseTop = floor - h * 0.11;
    final baseW = w * 0.78;
    final baseRect = Rect.fromLTRB(cx - baseW / 2, baseTop, cx + baseW / 2, floor);
    final rimH = w * 0.2;
    canvas.drawPath(
      Path()
        ..addRect(Rect.fromLTRB(baseRect.left, baseTop, baseRect.right, floor))
        ..addOval(Rect.fromCenter(center: Offset(cx, floor), width: baseW, height: rimH)),
      Paint()..shader = side(baseRect),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, baseTop), width: baseW, height: rimH),
      Paint()..color = Color.lerp(color.color, Colors.white, 0.3)!,
    );

    // Body: flares from the neck down to the base.
    final neckY = h * 0.42;
    final body = Path()
      ..moveTo(cx - w * 0.12, neckY)
      ..cubicTo(cx - w * 0.16, neckY + h * 0.2, cx - w * 0.33, baseTop - h * 0.06, cx - w * 0.33, baseTop)
      ..lineTo(cx + w * 0.33, baseTop)
      ..cubicTo(cx + w * 0.33, baseTop - h * 0.06, cx + w * 0.16, neckY + h * 0.2, cx + w * 0.12, neckY)
      ..close();
    canvas.drawPath(body, Paint()..shader = side(Rect.fromLTRB(cx - w * 0.33, neckY, cx + w * 0.33, baseTop)));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, baseTop), width: w * 0.66, height: rimH * 0.8),
      Paint()..shader = side(Rect.fromLTRB(cx - w * 0.33, baseTop - rimH, cx + w * 0.33, baseTop + rimH)),
    );

    // Collar.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, neckY), width: w * 0.42, height: w * 0.13),
      Paint()..shader = side(Rect.fromLTRB(cx - w * 0.21, neckY - w * 0.07, cx + w * 0.21, neckY + w * 0.07)),
    );

    // Head: a glossy ball with a face.
    final headR = w * 0.27;
    final head = Offset(cx, neckY - headR * 0.85);
    canvas.drawCircle(
      head,
      headR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          colors: [Color.lerp(color.color, Colors.white, 0.6)!, color.color, color.dark],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: head, radius: headR)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: head + Offset(-headR * 0.35, -headR * 0.5), width: headR * 0.7, height: headR * 0.35),
      Paint()..color = Colors.white.withValues(alpha: 0.6),
    );
    _drawFace(canvas, head + Offset(0, headR * 0.05), headR, blink: blink, happy: happy);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PawnPainter old) =>
      old.color != color || old.lift != lift || old.glow != glow || old.blink != blink || old.happy != happy;
}

class _TokenPainter extends CustomPainter {
  _TokenPainter({
    required this.color,
    required this.lift,
    required this.glow,
    required this.blink,
    required this.happy,
  });

  final PlayerColor color;

  /// 0 resting .. 1 fully raised (bouncing).
  final double lift;
  final double glow;
  final double blink;
  final bool happy;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final base = Offset(s / 2, s * 0.62);
    final up = s * 0.14 * lift;
    final r = s * 0.40;
    final body = base - Offset(0, up);

    // Glow when it's this colour's turn: a bright halo and a pulsing ring.
    if (glow > 0) {
      final o = base + Offset(0, s * 0.02);
      canvas.drawCircle(
        o,
        r * (1.15 + 0.2 * glow),
        Paint()
          ..color = Color.lerp(color.color, Colors.white, 0.35)!.withValues(alpha: 0.85 * glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.12),
      );
      canvas.drawCircle(
        o,
        r * (1.0 + 0.18 * glow),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.9 * glow)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.05,
      );
    }

    // Shadow: smaller and softer while lifted.
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(0, s * 0.2), width: r * (1.8 - 0.5 * lift), height: r * 0.55),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35 - 0.15 * lift)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
    );

    // Rim (the token's base) and the white ring.
    canvas.drawOval(
      Rect.fromCenter(center: body + Offset(0, s * 0.1), width: r * 2, height: r * 1.25),
      Paint()..color = color.dark,
    );
    canvas.drawCircle(body, r, Paint()..color = Colors.white);

    // Glossy dome.
    final dome = Rect.fromCircle(center: body, radius: r * 0.86);
    canvas.drawCircle(
      body,
      r * 0.86,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.0,
          colors: [Color.lerp(color.color, Colors.white, 0.55)!, color.color, color.dark],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(dome),
    );
    canvas.drawOval(
      Rect.fromCenter(center: body + Offset(-r * 0.3, -r * 0.42), width: r * 0.7, height: r * 0.36),
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );

    _drawFace(canvas, body, r, blink: blink, happy: happy);
  }

  @override
  bool shouldRepaint(_TokenPainter old) =>
      old.color != color || old.lift != lift || old.glow != glow || old.blink != blink || old.happy != happy;
}
