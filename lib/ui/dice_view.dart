import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// A 3D die: a cube drawn in perspective, tilted so three faces show. It
/// tumbles and hops while [rolling], then lands with [value] facing you
/// (or "ROLL" on its front before the first roll). Pulses when [canRoll].
class DiceView extends StatefulWidget {
  const DiceView({
    super.key,
    required this.value,
    required this.size,
    this.rolling = false,
    this.canRoll = false,
    this.accent = Colors.black,
    this.onTap,
  });

  final int? value;
  final double size;
  final bool rolling;
  final bool canRoll;
  final Color accent;
  final VoidCallback? onTap;

  @override
  State<DiceView> createState() => _DiceViewState();
}

/// Cube rotation (about the x axis, then the y axis) that brings each face
/// to the front. Opposite faces add up to 7.
const _faceAngles = <int, (double, double)>{
  1: (0, 0),
  6: (0, pi),
  3: (0, pi / 2),
  4: (0, -pi / 2),
  2: (pi / 2, 0),
  5: (-pi / 2, 0),
};

/// Each face's outward direction (x right, y down, -z towards you) and its
/// own turn from the front position.
const _faces = <(int, (double, double, double))>[
  (1, (0, 0, -1)),
  (6, (0, 0, 1)),
  (3, (1, 0, 0)),
  (4, (-1, 0, 0)),
  (2, (0, -1, 0)),
  (5, (0, 1, 0)),
];

class _DiceViewState extends State<DiceView> with TickerProviderStateMixin {
  final _rng = Random();

  /// Has it rolled yet? "ROLL" is written on its front only before then.
  bool _rolledOnce = false;

  /// Current cube angles.
  double _rx = 0, _ry = 0;

  // Tumbling.
  late final Ticker _spin = createTicker(_onSpin);
  Duration _lastTick = Duration.zero;
  double _vx = 0, _vy = 0, _spinTime = 0;

  // Landing.
  late final AnimationController _land =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..addListener(_onLand);
  double _fromX = 0, _fromY = 0, _toX = 0, _toY = 0;

  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  /// Tilt that shows the top and side faces while it tumbles. Once it has
  /// landed it turns to face the player straight on ([_tilt] 0); before the
  /// first roll it rests tilted so it reads as a cube.
  static const _tiltX = 0.42, _tiltY = 0.5;
  double _tilt = 1, _fromTilt = 1;

  @override
  void initState() {
    super.initState();
    final v = widget.value;
    _rolledOnce = v != null;
    _tilt = _rolledOnce ? 0 : 1;
    if (v != null) {
      _rx = _faceAngles[v]!.$1;
      _ry = _faceAngles[v]!.$2;
    }
    _sync(null);
  }

  @override
  void didUpdateWidget(DiceView old) {
    super.didUpdateWidget(old);
    _sync(old);
  }

  void _sync(DiceView? old) {
    if (widget.rolling && !_spin.isActive) {
      _land.stop();
      _rolledOnce = true;
      _vx = (9 + _rng.nextDouble() * 5) * (_rng.nextBool() ? 1 : -1);
      _vy = (8 + _rng.nextDouble() * 5) * (_rng.nextBool() ? 1 : -1);
      _spinTime = 0;
      _lastTick = Duration.zero;
      _spin.start();
    } else if (!widget.rolling && _spin.isActive) {
      _spin.stop();
      _landOn(widget.value);
    } else if (!widget.rolling && old != null && old.value != widget.value && widget.value != null) {
      _landOn(widget.value);
    }
    if (widget.canRoll) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  void _onSpin(Duration elapsed) {
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;
    setState(() {
      _spinTime += dt;
      _tilt = min(1, _tilt + dt * 5);
      _rx += _vx * dt;
      _ry += _vy * dt;
    });
  }

  /// Turn smoothly onto [value]'s face, carrying on in the direction it was
  /// spinning so it looks like it rolls to a stop.
  void _landOn(int? value) {
    final (tx, ty) = value == null ? (0.0, 0.0) : _faceAngles[value]!;
    double ahead(double from, double target, double dir) {
      var t = target + 2 * pi * ((from - target) / (2 * pi)).floorToDouble();
      if (dir >= 0) {
        while (t < from + pi * 0.6) {
          t += 2 * pi;
        }
      } else {
        while (t > from - pi * 0.6) {
          t -= 2 * pi;
        }
      }
      return t;
    }

    _fromTilt = _tilt;
    _fromX = _rx;
    _fromY = _ry;
    _toX = ahead(_rx, tx, _vx);
    _toY = ahead(_ry, ty, _vy);
    _land.forward(from: 0);
  }

  void _onLand() {
    final t = Curves.easeOutBack.transform(_land.value);
    final flat = Curves.easeInOutCubic.transform(_land.value);
    setState(() {
      _tilt = _rolledOnce ? _fromTilt * (1 - flat) : _fromTilt;
      _rx = _fromX + (_toX - _fromX) * t;
      _ry = _fromY + (_toY - _fromY) * t;
    });
  }

  @override
  void dispose() {
    _spin.dispose();
    _land.dispose();
    _pulse.dispose();
    super.dispose();
  }

  /// Hop height (0..1) while tumbling, and a little bounce as it lands.
  double get _hop {
    if (_spin.isActive) return (sin(_spinTime * 9)).abs() * 0.9;
    if (_land.isAnimating) return (sin(_land.value * pi)).abs() * 0.35 * (1 - _land.value);
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final edge = s * 0.62;
    final hop = _hop;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.canRoll ? widget.onTap : null,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) => SizedBox(
          width: s,
          height: s,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Glow inviting a tap.
              if (widget.canRoll)
                Container(
                  width: edge * 1.2,
                  height: edge * 1.2,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: widget.accent.withValues(alpha: 0.35 + 0.35 * _pulse.value),
                        blurRadius: s * 0.3,
                        spreadRadius: s * 0.04 * _pulse.value,
                      ),
                    ],
                  ),
                ),
              // Shadow on the "table": smaller while in the air.
              Positioned(
                bottom: s * 0.04,
                child: Container(
                  width: edge * (1.1 - 0.4 * hop),
                  height: edge * 0.22,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(edge),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.45 - 0.25 * hop), blurRadius: edge * 0.15),
                    ],
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(0, -s * 0.18 * hop - s * 0.04),
                child: Transform.scale(
                  scale: 1 + 0.06 * _pulse.value,
                  child: _cube(edge),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cube(double edge) {
    final h = edge / 2;
    final rotation = Matrix4.rotationX(_tiltX * _tilt)
      ..multiply(Matrix4.rotationY(-_tiltY * _tilt))
      ..multiply(Matrix4.rotationX(_rx))
      ..multiply(Matrix4.rotationY(_ry));
    final view = Matrix4.identity()
      ..setEntry(3, 2, 0.9 / (edge * 6))
      ..multiply(rotation);

    final visible = <Widget>[];
    for (final (value, (nx, ny, nz)) in _faces) {
      // Where this face points after the cube's turn.
      final nz2 = rotation.entry(2, 0) * nx + rotation.entry(2, 1) * ny + rotation.entry(2, 2) * nz;
      if (nz2 >= -0.02) continue; // facing away
      final facing = -nz2; // 1 = straight at you
      final faceTurn = switch (value) {
        1 => Matrix4.identity(),
        6 => Matrix4.rotationY(pi),
        3 => Matrix4.rotationY(-pi / 2),
        4 => Matrix4.rotationY(pi / 2),
        2 => Matrix4.rotationX(-pi / 2),
        _ => Matrix4.rotationX(pi / 2),
      };
      final m = view.clone()
        ..multiply(faceTurn)
        ..multiply(Matrix4.translationValues(0, 0, -h));
      final label = value == 1 && !_rolledOnce && widget.value == null;
      visible.add(Transform(
        alignment: Alignment.center,
        transform: m,
        child: _Face(value: value, edge: edge, light: facing, accent: widget.accent, showRoll: label),
      ));
    }
    return SizedBox(width: edge, height: edge, child: Stack(children: visible));
  }
}

/// One face of the die: ivory, shaded by how directly it faces you, with
/// rounded edges and pips (red on the 1).
class _Face extends StatelessWidget {
  const _Face({required this.value, required this.edge, required this.light, required this.accent, required this.showRoll});

  final int value;
  final double edge;
  final double light;
  final Color accent;
  final bool showRoll;

  @override
  Widget build(BuildContext context) {
    final shade = 0.55 + 0.45 * light;
    final base = Color.lerp(const Color(0xFF8D8D8D), const Color(0xFFFFFDF5), shade)!;
    return Container(
      width: edge,
      height: edge,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(edge * 0.14),
        gradient: RadialGradient(
          center: const Alignment(-0.4, -0.4),
          radius: 1.1,
          colors: [Color.lerp(base, Colors.white, 0.35)!, base, Color.lerp(base, Colors.black, 0.12)!],
          stops: const [0, 0.6, 1],
        ),
        border: Border.all(color: Color.lerp(base, Colors.black, 0.3)!, width: edge * 0.025),
      ),
      child: showRoll
          ? Center(
              child: FittedBox(
                child: Padding(
                  padding: EdgeInsets.all(edge * 0.08),
                  child: Text(tr.roll, style: TextStyle(fontWeight: FontWeight.w900, color: accent, fontSize: edge * 0.3)),
                ),
              ),
            )
          : CustomPaint(painter: _PipsPainter(value, shade)),
    );
  }
}

class _PipsPainter extends CustomPainter {
  _PipsPainter(this.value, this.shade);

  final int value;
  final double shade;

  static const _layouts = <int, List<(int, int)>>{
    1: [(1, 1)],
    2: [(0, 0), (2, 2)],
    3: [(0, 0), (1, 1), (2, 2)],
    4: [(0, 0), (2, 0), (0, 2), (2, 2)],
    5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
    6: [(0, 0), (0, 1), (0, 2), (2, 0), (2, 1), (2, 2)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final ink = value == 1 ? const Color(0xFFD32F2F) : const Color(0xFF1A1A1A);
    final r = size.width * (value == 1 ? 0.13 : 0.095);
    for (final (col, row) in _layouts[value]!) {
      final o = Offset(size.width * (0.25 + col * 0.25), size.height * (0.25 + row * 0.25));
      // A recessed pip: dark well with a light lower lip.
      canvas.drawCircle(o + Offset(0, r * 0.15), r, Paint()..color = Colors.white.withValues(alpha: 0.6 * shade));
      canvas.drawCircle(o, r, Paint()..color = ink);
      canvas.drawCircle(o - Offset(r * 0.3, r * 0.3), r * 0.3, Paint()..color = Colors.white.withValues(alpha: 0.25));
    }
  }

  @override
  bool shouldRepaint(_PipsPainter old) => old.value != value || old.shade != shade;
}
