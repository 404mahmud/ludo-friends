import 'package:material_ui/material_ui.dart';

/// A thin bar that drains over a turn's time limit. Turns red near the end.
class TurnTimerBar extends StatefulWidget {
  const TurnTimerBar({
    super.key,
    required this.startedAt,
    required this.limit,
    required this.color,
  });

  final DateTime startedAt;
  final Duration limit;
  final Color color;

  @override
  State<TurnTimerBar> createState() => _TurnTimerBarState();
}

class _TurnTimerBarState extends State<TurnTimerBar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.limit);

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void didUpdateWidget(TurnTimerBar old) {
    super.didUpdateWidget(old);
    if (old.startedAt != widget.startedAt || old.limit != widget.limit) _restart();
  }

  void _restart() {
    final elapsed = DateTime.now().difference(widget.startedAt);
    final limitMs = widget.limit.inMilliseconds;
    _c
      ..duration = widget.limit
      ..value = (elapsed.inMilliseconds / limitMs).clamp(0.0, 1.0);
    if (_c.value < 1) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: 1 - _c.value,
            minHeight: 5,
            backgroundColor: Colors.black.withValues(alpha: 0.08),
            color: _c.value > 0.75 ? Colors.red.shade700 : widget.color,
          ),
        ),
      );
}
