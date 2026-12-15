import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'palette.dart';

/// A playing piece. Pulses with a glow when it can be moved.
class TokenView extends StatefulWidget {
  const TokenView({
    super.key,
    required this.color,
    required this.size,
    this.highlight = false,
    this.onTap,
  });

  final PlayerColor color;
  final double size;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  State<TokenView> createState() => _TokenViewState();
}

class _TokenViewState extends State<TokenView> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 550));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TokenView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.highlight) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.highlight ? widget.onTap : null,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final t = _pulse.value;
          return Transform.scale(
            scale: 1 + 0.12 * t,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.color,
                border: Border.all(color: Colors.white, width: s * 0.12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: s * 0.08,
                    offset: Offset(0, s * 0.06),
                  ),
                  if (widget.highlight)
                    BoxShadow(
                      color: widget.color.dark.withValues(alpha: 0.5 + 0.4 * t),
                      blurRadius: s * (0.2 + 0.3 * t),
                      spreadRadius: s * (0.05 + 0.1 * t),
                    ),
                ],
              ),
              child: Center(
                child: Container(
                  width: s * 0.32,
                  height: s * 0.32,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.dark),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
