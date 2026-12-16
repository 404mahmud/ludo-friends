import 'dart:math';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../engine/engine.dart';
import '../l10n/strings.dart';
import 'palette.dart';
import 'token_view.dart';

/// The end-of-game screen: the board blurs behind frosted glass, fireworks
/// burst across the screen and the winner is crowned. Pops with 'home' or
/// 'again'.
/// What the winner screen shows: who finished where, and their names.
class WinnerInfo {
  const WinnerInfo({required this.rankings, required this.title, required this.nameOf, this.forfeited = const []});

  final List<PlayerColor> rankings;
  final String title;
  final String Function(PlayerColor c) nameOf;
  final List<PlayerColor> forfeited;
}

Future<String?> showWinnerScreen(BuildContext context, WinnerInfo game, {required bool canRematch}) {
  Haptics.celebrate();
  return Navigator.of(context).push<String>(
    PageRouteBuilder(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, _, _) => _WinnerScreen(game: game, canRematch: canRematch),
      transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _WinnerScreen extends StatefulWidget {
  const _WinnerScreen({required this.game, required this.canRematch});

  final WinnerInfo game;
  final bool canRematch;

  @override
  State<_WinnerScreen> createState() => _WinnerScreenState();
}

class _WinnerScreenState extends State<_WinnerScreen> with TickerProviderStateMixin {
  late final AnimationController _fireworks =
      AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  final _sky = _Sky();

  @override
  void dispose() {
    _fireworks.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final ranks = game.rankings;
    final winner = ranks.first;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // Frosted glass over the finished board.
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: ColoredBox(color: (dark ? Colors.black : Colors.white).withValues(alpha: dark ? 0.35 : 0.25)),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: AnimatedBuilder(
                    animation: _enter,
                    builder: (context, child) {
                      final t = Curves.elasticOut.transform(_enter.value);
                      return Transform.scale(scale: 0.6 + 0.4 * t, child: Opacity(opacity: _enter.value.clamp(0, 1), child: child));
                    },
                    child: _card(context, game, ranks, winner, dark),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _fireworks,
                  builder: (context, _) => CustomPaint(painter: _FireworksPainter(_sky, _fireworks.lastElapsedDuration)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, WinnerInfo game, List<PlayerColor> ranks, PlayerColor winner, bool dark) {
    final glass = (dark ? Colors.black : Colors.white).withValues(alpha: dark ? 0.35 : 0.55);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            color: glass,
            border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [winner.color.withValues(alpha: 0.35), glass, glass],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _Trophy(),
              const SizedBox(height: 8),
              SizedBox(width: 84, height: 84, child: TokenView(color: winner, size: 84, highlight: true)),
              const SizedBox(height: 8),
              Text(
                game.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: dark ? Colors.white : const Color(0xFF212121),
                  shadows: [Shadow(color: winner.color.withValues(alpha: 0.6), blurRadius: 16)],
                ),
              ),
              const SizedBox(height: 4),
              Text(tr.results, style: TextStyle(color: dark ? Colors.white70 : Colors.black54, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              for (var i = 0; i < ranks.length; i++) _rankRow(game, ranks[i], i, dark),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Haptics.tap();
                        Navigator.pop(context, 'home');
                      },
                      icon: const Icon(Icons.home),
                      label: Text(tr.home),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    ),
                  ),
                  if (widget.canRematch) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Haptics.medium();
                          Navigator.pop(context, 'again');
                        },
                        icon: const Icon(Icons.replay),
                        label: Text(tr.playAgain),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rankRow(WinnerInfo game, PlayerColor c, int i, bool dark) {
    final left = game.forfeited.contains(c);
    final medal = const ['🥇', '🥈', '🥉', '🎖️'][i];
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + 150 * i),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(40 * (1 - t), 0), child: child),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: c.color.withValues(alpha: i == 0 ? 0.35 : 0.18),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.color.withValues(alpha: 0.7)),
        ),
        child: Row(
          children: [
            Text(medal, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 8),
            SizedBox(width: 28, height: 28, child: TokenView(color: c, size: 28)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                game.nameOf(c),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, color: dark ? Colors.white : Colors.black87),
              ),
            ),
            Text(
              left ? tr.left : tr.ordinal(i),
              style: TextStyle(fontWeight: FontWeight.w800, color: dark ? Colors.white : Colors.black87),
            ),
          ],
        ),
      ),
    );
  }
}

/// A gold trophy that gently sways.
class _Trophy extends StatefulWidget {
  const _Trophy();

  @override
  State<_Trophy> createState() => _TrophyState();
}

class _TrophyState extends State<_Trophy> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Transform.rotate(
          angle: (Curves.easeInOut.transform(_c.value) - 0.5) * 0.2,
          child: Transform.scale(scale: 1 + 0.06 * _c.value, child: child),
        ),
        child: const Text('🏆', style: TextStyle(fontSize: 64)),
      );
}

/// Fireworks: rockets rise, burst into sparks that fall and fade, and new
/// ones keep launching.
class _Sky {
  final _rng = Random();
  final List<_Burst> bursts = [];
  Duration _last = Duration.zero;
  double _nextLaunch = 0;

  static const _colors = [
    Color(0xFFFF5252), Color(0xFFFFD740), Color(0xFF69F0AE), Color(0xFF40C4FF),
    Color(0xFFE040FB), Color(0xFFFF6E40), Color(0xFFFFFFFF),
  ];

  void advance(Duration now, Size size) {
    var dt = (now - _last).inMicroseconds / 1e6;
    if (dt < 0 || dt > 0.1) dt = 0.016;
    _last = now;
    _nextLaunch -= dt;
    if (_nextLaunch <= 0) {
      _nextLaunch = 0.22 + _rng.nextDouble() * 0.4;
      bursts.add(_Burst(
        x: size.width * (0.12 + 0.76 * _rng.nextDouble()),
        targetY: size.height * (0.08 + 0.55 * _rng.nextDouble()),
        startY: size.height + 10,
        color: _colors[_rng.nextInt(_colors.length)],
        rng: _rng,
      ));
    }
    for (final b in bursts) {
      b.update(dt);
    }
    bursts.removeWhere((b) => b.done);
  }
}

class _Spark {
  _Spark(this.vx, this.vy, this.color);
  double x = 0, y = 0;
  double vx, vy;
  final Color color;
}

class _Burst {
  _Burst({required this.x, required this.targetY, required this.startY, required this.color, required this.rng})
      : y = startY;

  final double x, targetY, startY;
  final Color color;
  final Random rng;
  double y;
  bool exploded = false;
  double age = 0;
  final List<_Spark> sparks = [];

  bool get done => exploded && age > 1.8;

  void update(double dt) {
    if (!exploded) {
      y -= dt * (startY - targetY) * 1.6;
      if (y <= targetY) {
        exploded = true;
        final n = 60 + rng.nextInt(30);
        final second = _Sky._colors[rng.nextInt(_Sky._colors.length)];
        for (var i = 0; i < n; i++) {
          final a = 2 * pi * i / n + rng.nextDouble() * 0.2;
          final speed = 150 + rng.nextDouble() * 180;
          sparks.add(_Spark(cos(a) * speed, sin(a) * speed, i.isEven ? color : second));
        }
      }
      return;
    }
    age += dt;
    for (final s in sparks) {
      s.vy += 120 * dt; // gravity
      s.vx *= 1 - 1.2 * dt; // air drag
      s.vy *= 1 - 1.2 * dt;
      s.x += s.vx * dt;
      s.y += s.vy * dt;
    }
  }
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.sky, this.now);

  final _Sky sky;
  final Duration? now;

  @override
  void paint(Canvas canvas, Size size) {
    sky.advance(now ?? Duration.zero, size);
    for (final b in sky.bursts) {
      if (!b.exploded) {
        canvas.drawCircle(Offset(b.x, b.y), 3, Paint()..color = b.color);
        canvas.drawLine(
          Offset(b.x, b.y),
          Offset(b.x, b.y + 22),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [b.color, b.color.withValues(alpha: 0)],
            ).createShader(Rect.fromLTWH(b.x - 2, b.y, 4, 22))
            ..strokeWidth = 2,
        );
        continue;
      }
      final fade = (1 - b.age / 1.8).clamp(0.0, 1.0);
      final glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      for (final s in b.sparks) {
        final p = Offset(b.x + s.x, b.y + s.y);
        canvas.drawCircle(p, 8, glow..color = s.color.withValues(alpha: 0.4 * fade));
        canvas.drawCircle(p, 3.2, Paint()..color = s.color.withValues(alpha: fade));
        canvas.drawCircle(p, 1.4, Paint()..color = Colors.white.withValues(alpha: fade));
      }
      if (b.age < 0.15) {
        canvas.drawCircle(
          Offset(b.x, b.y),
          70 * (1 - b.age / 0.15),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.5 * (1 - b.age / 0.15))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => true;
}
