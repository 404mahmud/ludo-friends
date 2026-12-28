import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../engine/engine.dart';
import 'palette.dart';

/// Shrinks a little while pressed and springs back, with a tap of
/// vibration.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        Haptics.tap();
        setState(() => _down = true);
      },
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class RoundIcon extends StatelessWidget {
  const RoundIcon({super.key, required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Pressable(
          onTap: onTap,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.22)),
            child: Icon(icon, color: Colors.white),
          ),
        ),
      );
}

/// The drifting gradient sky with soft floating bubbles behind the home
/// screens.
class AnimatedBackdrop extends StatefulWidget {
  const AnimatedBackdrop({super.key, required this.child});

  final Widget child;

  @override
  State<AnimatedBackdrop> createState() => _AnimatedBackdropState();
}

class _AnimatedBackdropState extends State<AnimatedBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(painter: _Backdrop(_c.value, dark)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _Backdrop extends CustomPainter {
  _Backdrop(this.t, this.dark);

  final double t;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final a = 2 * pi * t;
    final rect = Offset.zero & size;
    final colors = dark
        ? const [Color(0xFF1A1033), Color(0xFF2A1458), Color(0xFF0D1B3D)]
        : const [Color(0xFF7E57C2), Color(0xFF5E35B1), Color(0xFF3949AB)];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(cos(a), sin(a)),
          end: Alignment(-cos(a), -sin(a)),
          colors: colors,
        ).createShader(rect),
    );
    for (var i = 0; i < 12; i++) {
      final c = PlayerColor.values[i % 4].color;
      final phase = i * 0.83;
      final x = size.width * (0.5 + 0.45 * sin(a + phase * 1.7));
      final y = size.height * ((i / 12 + t * (0.3 + i % 3 * 0.1)) % 1.0);
      final r = 18.0 + 22 * ((i * 37) % 10) / 10;
      canvas.drawCircle(
        Offset(x, size.height - y),
        r,
        Paint()
          ..color = c.withValues(alpha: dark ? 0.16 : 0.22)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.5),
      );
    }
  }

  @override
  bool shouldRepaint(_Backdrop old) => old.t != t || old.dark != dark;
}

/// Slides and fades [child] in, [order] steps after [enter] starts.
Widget entrance(Animation<double> enter, int order, Widget child) => AnimatedBuilder(
      animation: enter,
      builder: (context, child) {
        final start = (0.12 * order).clamp(0.0, 0.7);
        final t = Curves.easeOutBack.transform(((enter.value - start) / 0.4).clamp(0.0, 1.0));
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 40 * (1 - t)), child: child),
        );
      },
      child: child,
    );

/// A big colourful card for one way to play, with its choices.
class ModeCard extends StatelessWidget {
  const ModeCard({super.key, required this.icon, required this.title, required this.subtitle, required this.colors, required this.actions});

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final List<Choice> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.25)),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                    Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: ChoiceButton(choice: actions[i], accent: colors.last)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class Choice {
  const Choice({required this.label, required this.onTap, this.seats = const [], this.icon});

  final String label;
  final VoidCallback onTap;
  final List<PlayerColor> seats;
  final IconData? icon;
}

/// A white button with the players' coloured balls hopping in a wave.
class ChoiceButton extends StatefulWidget {
  const ChoiceButton({super.key, required this.choice, required this.accent});

  final Choice choice;
  final Color accent;

  @override
  State<ChoiceButton> createState() => _ChoiceButtonState();
}

class _ChoiceButtonState extends State<ChoiceButton> with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final choice = widget.choice;
    return Pressable(
      onTap: choice.onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (choice.seats.isNotEmpty)
              SizedBox(
                height: 24,
                child: AnimatedBuilder(
                  animation: _wave,
                  builder: (context, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < choice.seats.length; i++)
                        Transform.translate(
                          offset: Offset(0, -8 * max(0.0, sin(2 * pi * (_wave.value - i * 0.12)))),
                          child: Container(
                            width: 15,
                            height: 15,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.black87, width: 1.2),
                              gradient: RadialGradient(
                                center: const Alignment(-0.3, -0.4),
                                colors: [choice.seats[i].light, choice.seats[i].color, choice.seats[i].dark],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              )
            else if (choice.icon != null)
              Icon(choice.icon, color: widget.accent),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                choice.label,
                textAlign: TextAlign.center,
                style: TextStyle(color: widget.accent, fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The credit at the bottom of the home screen and the settings.
class CreditLine extends StatelessWidget {
  const CreditLine({super.key});

  @override
  Widget build(BuildContext context) => Text(
        'Experimented by 53Z4N',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12, fontWeight: FontWeight.w600),
      );
}
