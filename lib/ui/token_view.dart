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
    this.onTap,
  });

  final PlayerColor color;
  final double size;
  final bool highlight;
  final bool moving;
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
    if (widget.highlight) {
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
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _TokenPainter(
              color: widget.color,
              lift: widget.highlight ? t : (widget.moving ? 0.6 : 0),
              glow: widget.highlight ? 0.5 + 0.5 * t : 0,
              blink: _blink.value,
              happy: widget.moving,
            ),
          );
        },
      ),
    );
  }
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

    // Glow ring on the board when this token can be moved.
    if (glow > 0) {
      canvas.drawCircle(
        base + Offset(0, s * 0.06),
        r * (1.05 + 0.15 * glow),
        Paint()
          ..color = color.color.withValues(alpha: 0.35 * glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.08),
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

    // Face.
    final eyeY = body.dy - r * 0.02;
    for (final dx in [-r * 0.3, r * 0.3]) {
      final eye = Offset(body.dx + dx, eyeY);
      if (happy) {
        // ^ ^ while hopping along.
        canvas.drawPath(
          Path()
            ..moveTo(eye.dx - r * 0.14, eye.dy + r * 0.05)
            ..quadraticBezierTo(eye.dx, eye.dy - r * 0.16, eye.dx + r * 0.14, eye.dy + r * 0.05),
          Paint()
            ..color = const Color(0xFF212121)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.08
            ..strokeCap = StrokeCap.round,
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
    // Smile.
    canvas.drawPath(
      Path()
        ..moveTo(body.dx - r * 0.2, body.dy + r * 0.3)
        ..quadraticBezierTo(body.dx, body.dy + (happy ? 0.58 : 0.45) * r, body.dx + r * 0.2, body.dy + r * 0.3),
      Paint()
        ..color = const Color(0xFF212121)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.07
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TokenPainter old) =>
      old.color != color || old.lift != lift || old.glow != glow || old.blink != blink || old.happy != happy;
}
