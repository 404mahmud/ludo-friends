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
import 'game_cards.dart';
import 'home_widgets.dart';
import 'mode_screen.dart';
import 'online_menu_screen.dart';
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

  void _openGame(GameKind kind) => _push(context, ModeScreen(kind: kind, onlineBackend: widget.onlineBackend));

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
  Widget _entrance(int order, Widget child) => entrance(_enter, order, child);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: AnimatedBackdrop(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        RoundIcon(icon: Icons.tune, tooltip: tr.settings, onTap: () => showSettingsSheet(context)),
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
                      GameCard(
                        tag: GameKind.classic,
                        art: const ClassicArt(),
                        title: tr.classicLudo,
                        subtitle: tr.classicHint,
                        colors: const [Color(0xFFEC407A), Color(0xFF8E24AA)],
                        playLabel: tr.play,
                        onTap: () => _openGame(GameKind.classic),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _entrance(
                      3,
                      GameCard(
                        tag: GameKind.snakes,
                        art: const SnakesArt(),
                        title: tr.snakeLudo,
                        subtitle: tr.snakeHint,
                        colors: const [Color(0xFF66BB6A), Color(0xFF00897B)],
                        playLabel: tr.play,
                        phase: 0.5,
                        onTap: () => _openGame(GameKind.snakes),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _entrance(
                      4,
                      Pressable(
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
                    const SizedBox(height: 18),
                    _entrance(4, const CreditLine()),
                  ],
                ),
              ),
            ),
          ),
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
