import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import '../l10n/strings.dart';

/// A die. Shows [value] (or "ROLL" when null), tumbles while [rolling],
/// and pulses when [canRoll] to invite a tap.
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

class _DiceViewState extends State<DiceView> with SingleTickerProviderStateMixin {
  final _rng = Random();
  Timer? _tumble;
  int _face = 1;
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(DiceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.rolling) {
      _tumble ??= Timer.periodic(const Duration(milliseconds: 70), (_) {
        setState(() => _face = _rng.nextInt(6) + 1);
      });
    } else {
      _tumble?.cancel();
      _tumble = null;
    }
    if (widget.canRoll) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _tumble?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final face = widget.rolling ? _face : widget.value;
    return GestureDetector(
      onTap: widget.canRoll ? widget.onTap : null,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) => Transform.rotate(
          angle: widget.rolling ? (_face - 3.5) * 0.18 : 0,
          child: Transform.scale(
            scale: 1 + 0.08 * _pulse.value,
            child: Container(
              width: s,
              height: s,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(s * 0.2),
                border: Border.all(color: widget.accent, width: s * 0.05),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: s * 0.1,
                    offset: Offset(0, s * 0.05),
                  ),
                  if (widget.canRoll)
                    BoxShadow(
                      color: widget.accent.withValues(alpha: 0.35 + 0.35 * _pulse.value),
                      blurRadius: s * 0.3,
                      spreadRadius: s * 0.05 * _pulse.value,
                    ),
                ],
              ),
              child: face == null
                  ? Center(
                      child: Text(
                        tr.roll,
                        style: TextStyle(
                          fontSize: s * 0.24,
                          fontWeight: FontWeight.w900,
                          color: widget.accent,
                        ),
                      ),
                    )
                  : CustomPaint(painter: _PipsPainter(face)),
            ),
          ),
        ),
      ),
    );
  }
}

class _PipsPainter extends CustomPainter {
  _PipsPainter(this.value);

  final int value;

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
    final paint = Paint()..color = const Color(0xFF212121);
    for (final (col, row) in _layouts[value]!) {
      canvas.drawCircle(
        Offset(size.width * (0.25 + col * 0.25), size.height * (0.25 + row * 0.25)),
        size.width * 0.09,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PipsPainter oldDelegate) => oldDelegate.value != value;
}
