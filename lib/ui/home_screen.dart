import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_settings.dart';
import '../engine/engine.dart';
import '../l10n/strings.dart';
import '../online/invite.dart';
import '../online/room.dart';
import 'game_screen.dart';
import 'online_menu_screen.dart';
import 'palette.dart';
import 'settings_sheet.dart';
import 'token_view.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onlineBackend, this.inviteLinks});

  /// Null when online play isn't set up (no Firebase config).
  final RoomBackend? onlineBackend;

  /// Links the app was opened with (invite links), if any.
  final Stream<Uri>? inviteLinks;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  StreamSubscription<Uri>? _links;

  /// Drives the drifting background and the entrance of the cards.
  late final AnimationController _ambient =
      AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..forward();
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _links = widget.inviteLinks?.listen(_onLink, onError: (Object _) {});
  }

  @override
  void dispose() {
    _links?.cancel();
    _ambient.dispose();
    _enter.dispose();
    super.dispose();
  }

  /// Opened from an invite: show "Join game" with the code filled in, on top
  /// of whatever is open (a game in progress is kept, not thrown away).
  void _onLink(Uri uri) {
    final code = Invite.codeFrom(uri);
    if (code == null || !mounted) return;
    _openOnline(context, invitedCode: code);
  }

  void _push(BuildContext context, Widget screen) {
    Haptics.medium();
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _openOnline(BuildContext context, {String? invitedCode}) {
    final backend = widget.onlineBackend;
    if (backend == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.onlineNotSetUp)));
      return;
    }
    _push(context, OnlineMenuScreen(backend: backend, invitedCode: invitedCode));
  }

  /// Shares this installed app (the APK itself), so a friend can install it
  /// from WhatsApp, Messenger, Bluetooth, Nearby Share, Drive and so on.
  Future<void> _shareApp() async {
    if (_sharing) return;
    Haptics.medium();
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await const MethodChannel('ludo/app').invokeMethod<String>('copyApk');
      if (path == null) throw StateError('no apk');
      await SharePlus.instance.share(ShareParams(
        files: [XFile(path, mimeType: 'application/vnd.android.package-archive', name: 'LudoFriends.apk')],
        text: tr.shareAppText,
        subject: tr.appName,
      ));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(tr.shareAppFailed)));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  /// A card that slides and fades in, [order] steps after the screen opens.
  Widget _entrance(int order, Widget child) => AnimatedBuilder(
        animation: _enter,
        builder: (context, child) {
          final start = (0.12 * order).clamp(0.0, 0.7);
          final t = Curves.easeOutBack.transform(((_enter.value - start) / 0.4).clamp(0.0, 1.0));
          return Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.translate(offset: Offset(0, 40 * (1 - t)), child: child),
          );
        },
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _ambient,
              builder: (context, _) => CustomPaint(painter: _Backdrop(_ambient.value, dark)),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _RoundIcon(icon: Icons.tune, tooltip: tr.settings, onTap: () => showSettingsSheet(context)),
                      ],
                    ),
                    _entrance(0, const _Logo()),
                    const SizedBox(height: 6),
                    _entrance(
                      0,
                      Text(
                        tr.appName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.5,
                          shadows: [Shadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 3))],
                        ),
                      ),
                    ),
                    _entrance(
                      1,
                      Text(
                        tr.tagline,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 22),
                    _entrance(
                      2,
                      _ModeCard(
                        icon: Icons.groups_rounded,
                        title: tr.playOnPhone,
                        subtitle: tr.passAndPlay,
                        colors: const [Color(0xFFFF7043), Color(0xFFE53935)],
                        actions: [
                          _Choice(label: tr.players(2), seats: const [PlayerColor.red, PlayerColor.yellow], onTap: () => _push(context, GameScreen.local(2))),
                          _Choice(label: tr.players(4), seats: PlayerColor.values, onTap: () => _push(context, GameScreen.local(4))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _entrance(
                      3,
                      _ModeCard(
                        icon: Icons.smart_toy_rounded,
                        title: tr.playComputer,
                        subtitle: tr.vsComputerHint,
                        colors: const [Color(0xFF26A69A), Color(0xFF2E7D32)],
                        actions: [
                          _Choice(label: tr.opponents(1), seats: const [PlayerColor.red, PlayerColor.yellow], onTap: () => _push(context, GameScreen.vsComputer(1))),
                          _Choice(label: tr.opponents(3), seats: PlayerColor.values, onTap: () => _push(context, GameScreen.vsComputer(3))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _entrance(
                      4,
                      _ModeCard(
                        icon: Icons.public_rounded,
                        title: tr.playOnline,
                        subtitle: tr.onlineHint,
                        colors: const [Color(0xFF42A5F5), Color(0xFF3949AB)],
                        actions: [_Choice(label: tr.onlineButton, icon: Icons.qr_code_2_rounded, onTap: () => _openOnline(context))],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _entrance(
                      5,
                      _Pressable(
                        onTap: _shareApp,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            color: Colors.white.withValues(alpha: dark ? 0.1 : 0.2),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                                child: _sharing
                                    ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 3))
                                    : const Icon(Icons.share_rounded, color: Color(0xFF5E35B1)),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(tr.shareApp, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                                    Text(tr.shareAppSubtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, color: Colors.white),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Four pawns hopping in turn around a spinning die.
class _Logo extends StatefulWidget {
  const _Logo();

  @override
  State<_Logo> createState() => _LogoState();
}

class _LogoState extends State<_Logo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 130,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value;
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i == 2)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Transform.rotate(
                      angle: sin(v * 2 * pi) * 0.35,
                      child: Transform.translate(
                        offset: Offset(0, -18 - 10 * sin(v * 2 * pi).abs()),
                        child: const _MiniDie(),
                      ),
                    ),
                  ),
                Transform.translate(
                  // Each pawn hops in its own quarter of the cycle.
                  offset: Offset(0, -26 * _hop(v, i)),
                  child: SizedBox(
                    width: 54,
                    height: 54,
                    child: TokenView(color: PlayerColor.values[i], size: 54, glow: true),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  static double _hop(double v, int i) {
    final local = (v - i * 0.25) % 1.0;
    return local < 0.25 ? sin(local / 0.25 * pi) : 0;
  }
}

class _MiniDie extends StatelessWidget {
  const _MiniDie();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.all(7),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < 9; i++)
            Center(
              child: [0, 2, 4, 6, 8].contains(i)
                  ? Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: i == 4 ? const Color(0xFFE53935) : Colors.black87),
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}

/// A big colourful card for one way to play, with its choices.
class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.icon, required this.title, required this.subtitle, required this.colors, required this.actions});

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final List<_Choice> actions;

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
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _ChoiceButton(choice: actions[i], accent: colors.last)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Choice {
  const _Choice({required this.label, required this.onTap, this.seats = const [], this.icon});

  final String label;
  final VoidCallback onTap;
  final List<PlayerColor> seats;
  final IconData? icon;
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({required this.choice, required this.accent});

  final _Choice choice;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      onTap: choice.onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (choice.seats.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final c in choice.seats)
                    Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(center: const Alignment(-0.3, -0.4), colors: [c.light, c.color, c.dark]),
                      ),
                    ),
                ],
              )
            else if (choice.icon != null)
              Icon(choice.icon, color: accent),
            const SizedBox(height: 6),
            Text(
              choice.label,
              textAlign: TextAlign.center,
              style: TextStyle(color: accent, fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shrinks a little while pressed and springs back, with a tap of
/// vibration.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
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

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: _Pressable(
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

/// A slowly shifting gradient sky with soft floating bubbles in the four
/// player colours.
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
