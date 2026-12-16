import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/engine.dart';
import '../l10n/strings.dart';
import '../online/room.dart';
import 'game_cards.dart';
import 'home_widgets.dart';
import 'lobby_screen.dart';
import 'palette.dart';
import '../app_settings.dart';

/// Pick a name, then create a game (and get a code) or join one with a code.
class OnlineMenuScreen extends StatefulWidget {
  const OnlineMenuScreen({super.key, required this.backend, this.invitedCode, this.game = GameKind.classic});

  final RoomBackend backend;

  /// The game a new room is created for. Joining with a code joins
  /// whichever game that room is.
  final GameKind game;

  /// Set when the app was opened from an invite link.
  final String? invitedCode;

  @override
  State<OnlineMenuScreen> createState() => _OnlineMenuScreenState();
}

class _OnlineMenuScreenState extends State<OnlineMenuScreen> with SingleTickerProviderStateMixin {
  static const _nameKey = 'playerName';

  final _name = TextEditingController();
  late final _code = TextEditingController(text: widget.invitedCode);
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  int _players = 2;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted && _name.text.isEmpty) _name.text = prefs.getString(_nameKey) ?? '';
    });
    // Sign in early (also tidies up expired rooms). Failures surface later,
    // when the player actually creates or joins a game.
    widget.backend.signIn().catchError((_) {});
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _enter.dispose();
    super.dispose();
  }

  String? get _cleanName {
    final n = _name.text.trim();
    if (n.isEmpty) {
      _toast(tr.enterNameFirst);
      return null;
    }
    return n.length > 16 ? n.substring(0, 16) : n;
  }

  void _toast(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _run(Future<String> Function(String name) task) async {
    final name = _cleanName;
    if (name == null || _working) return;
    setState(() => _working = true);
    try {
      (await SharedPreferences.getInstance()).setString(_nameKey, name);
      final code = await task(name);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => LobbyScreen(backend: widget.backend, code: code)),
      );
    } on RoomException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast(tr.somethingWrong);
      debugPrint('Online error: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _create() =>
      _run((name) => widget.backend.createRoom(maxPlayers: _players, name: name, game: widget.game));

  Future<void> _join() => _run((name) async {
        final code = Room.normalizeCode(_code.text);
        if (code.length != Room.codeLength) {
          throw RoomException(tr.codeLength(Room.codeLength));
        }
        await widget.backend.joinRoom(code, name: name);
        return code;
      });

  void _pick(int players) {
    if (_players == players) return;
    Haptics.tap();
    setState(() => _players = players);
  }

  @override
  Widget build(BuildContext context) {
    final snakes = widget.game == GameKind.snakes;
    final invited = widget.invitedCode;
    return Scaffold(
      body: AnimatedBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AbsorbPointer(
                absorbing: _working,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                  children: [
                    Row(
                      children: [
                        RoundIcon(
                          icon: Icons.arrow_back_rounded,
                          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                          onTap: () => Navigator.maybePop(context),
                        ),
                      ],
                    ),
                    entrance(_enter, 0, const Center(child: _GlobeArt())),
                    entrance(
                      _enter,
                      0,
                      Text(
                        tr.playOnline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          shadows: [
                            Shadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 3)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    entrance(
                      _enter,
                      1,
                      Center(
                        child: _GamePill(
                          icon: snakes ? Icons.stairs_rounded : Icons.grid_view_rounded,
                          label: snakes ? tr.snakeLudo : tr.classicLudo,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    entrance(_enter, 2, _NameField(controller: _name)),
                    if (invited != null) ...[
                      const SizedBox(height: 16),
                      entrance(
                        _enter,
                        2,
                        _SectionCard(
                          colors: const [Color(0xFFFFB300), Color(0xFFF4511E)],
                          icon: Icons.mark_email_unread_rounded,
                          title: tr.invited,
                          subtitle: tr.invitedBody(invited),
                          children: [
                            _PulseButton(
                              label: tr.joinGameCode(invited),
                              icon: Icons.login_rounded,
                              accent: const Color(0xFFE64A19),
                              onTap: _join,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    entrance(
                      _enter,
                      3,
                      _SectionCard(
                        colors: const [Color(0xFF42A5F5), Color(0xFF3949AB)],
                        icon: Icons.add_circle_rounded,
                        title: tr.startNewGame,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _CountChoice(
                                  label: tr.players(2),
                                  seats: Room.seatOrder(2),
                                  selected: _players == 2,
                                  accent: const Color(0xFF3949AB),
                                  onTap: () => _pick(2),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _CountChoice(
                                  label: tr.upToFour,
                                  seats: Room.seatOrder(4),
                                  selected: _players == 4,
                                  accent: const Color(0xFF3949AB),
                                  onTap: () => _pick(4),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _PulseButton(
                            label: tr.createGame,
                            icon: Icons.add_rounded,
                            accent: const Color(0xFF3949AB),
                            onTap: _create,
                            pulse: invited == null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    entrance(
                      _enter,
                      4,
                      Row(
                        children: [
                          Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 1.5)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(tr.or, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                          Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 1.5)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    entrance(
                      _enter,
                      5,
                      _SectionCard(
                        colors: const [Color(0xFF26A69A), Color(0xFF2E7D32)],
                        icon: Icons.group_add_rounded,
                        title: tr.joinFriend,
                        children: [
                          _CodeField(controller: _code, onSubmitted: _join),
                          const SizedBox(height: 12),
                          _PulseButton(
                            label: tr.joinGame,
                            icon: Icons.login_rounded,
                            accent: const Color(0xFF2E7D32),
                            onTap: _join,
                            pulse: false,
                          ),
                        ],
                      ),
                    ),
                    if (_working) ...[
                      const SizedBox(height: 24),
                      const Center(child: CircularProgressIndicator(color: Colors.white)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GamePill extends StatelessWidget {
  const _GamePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          ],
        ),
      );
}

class _NameField extends StatelessWidget {
  const _NameField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 6),
            child: Text(tr.yourName, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          _field(),
        ],
      );

  Widget _field() => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 12, offset: const Offset(0, 5))],
        ),
        child: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          maxLength: 16,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF311B92)),
          decoration: InputDecoration(
            hintText: tr.yourName,
            hintStyle: const TextStyle(color: Color(0xFFB39DDB), fontWeight: FontWeight.w600),
            counterText: '',
            filled: true,
            fillColor: Colors.white,
            prefixIcon: const Icon(Icons.person_rounded, color: Color(0xFF5E35B1)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
          ),
        ),
      );
}

class _CodeField extends StatelessWidget {
  const _CodeField({required this.controller, required this.onSubmitted});

  final TextEditingController controller;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        textCapitalization: TextCapitalization.characters,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 26, letterSpacing: 10, fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
          LengthLimitingTextInputFormatter(Room.codeLength),
        ],
        decoration: InputDecoration(
          hintText: 'CODE',
          hintStyle: TextStyle(color: Colors.green.shade200, letterSpacing: 10),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        ),
        onSubmitted: (_) => onSubmitted(),
      );
}

/// A glowing globe with the four tokens orbiting it.
class _GlobeArt extends StatefulWidget {
  const _GlobeArt();

  @override
  State<_GlobeArt> createState() => _GlobeArtState();
}

class _GlobeArtState extends State<_GlobeArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 190,
        height: 140,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(child: CustomPaint(painter: _OrbitPainter(_c.value, behind: true))),
              Transform.rotate(
                angle: sin(_c.value * 2 * pi) * 0.12,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(-0.3, -0.4),
                      colors: [Color(0xFF81D4FA), Color(0xFF1E88E5), Color(0xFF0D47A1)],
                    ),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [BoxShadow(color: const Color(0xFF42A5F5).withValues(alpha: 0.7), blurRadius: 24)],
                  ),
                  child: const Icon(Icons.public_rounded, color: Colors.white, size: 58),
                ),
              ),
              Positioned.fill(child: CustomPaint(painter: _OrbitPainter(_c.value, behind: false))),
            ],
          ),
        ),
      );
}

/// Tokens on a tilted orbit; [behind] draws the half behind the globe.
class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.t, {required this.behind});

  final double t;
  final bool behind;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rx = size.width * 0.44, ry = size.height * 0.2;
    if (behind) {
      canvas.drawOval(
        Rect.fromCenter(center: c, width: rx * 2, height: ry * 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: 0.35),
      );
    }
    for (var i = 0; i < 4; i++) {
      final a = 2 * pi * (t + i / 4);
      if ((sin(a) < 0) != behind) continue;
      final p = c + Offset(cos(a) * rx, sin(a) * ry);
      drawToken(canvas, p, 10 + 3 * (sin(a) + 1) / 2, PlayerColor.values[i]);
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.t != t;
}

/// A colourful card holding one way into an online game.
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.colors, required this.icon, required this.title, required this.children, this.subtitle});

  final List<Color> colors;
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
          border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1.5),
          boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.25)),
                  child: Icon(icon, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                ),
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!, style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      );
}

/// A player-count choice: the chosen one turns white and its seats hop
/// in a wave.
class _CountChoice extends StatefulWidget {
  const _CountChoice({required this.label, required this.seats, required this.selected, required this.accent, required this.onTap});

  final String label;
  final List<PlayerColor> seats;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_CountChoice> createState() => _CountChoiceState();
}

class _CountChoiceState extends State<_CountChoice> with SingleTickerProviderStateMixin {
  late final AnimationController _wave =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.selected;
    return Semantics(
      button: true,
      selected: on,
      child: Pressable(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: on ? 1.0 : 0.95,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: on ? Colors.white : Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white, width: on ? 3 : 1.5),
              boxShadow: [if (on) BoxShadow(color: Colors.white.withValues(alpha: 0.5), blurRadius: 14)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 26,
                  child: AnimatedBuilder(
                    animation: _wave,
                    builder: (context, _) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < widget.seats.length; i++)
                          Transform.translate(
                            offset: Offset(0, on ? -8 * max(0.0, sin(2 * pi * (_wave.value - i * 0.12))) : 0),
                            child: _Dot(widget.seats[i]),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                      child: on
                          ? Padding(
                              key: const ValueKey('on'),
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(Icons.check_circle_rounded, color: widget.accent, size: 18),
                            )
                          : const SizedBox(key: ValueKey('off')),
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.label,
                          style: TextStyle(color: on ? widget.accent : Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final PlayerColor color;

  @override
  Widget build(BuildContext context) => Container(
        width: 16,
        height: 16,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.black87, width: 1.2),
          gradient: RadialGradient(
            center: const Alignment(-0.3, -0.4),
            colors: [color.light, color.color, color.dark],
          ),
        ),
      );
}

/// A big white pill button that gently breathes to invite a tap.
class _PulseButton extends StatefulWidget {
  const _PulseButton({required this.label, required this.icon, required this.accent, required this.onTap, this.pulse = true});

  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final bool pulse;

  @override
  State<_PulseButton> createState() => _PulseButtonState();
}

class _PulseButtonState extends State<_PulseButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    if (widget.pulse) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_PulseButton old) {
    super.didUpdateWidget(old);
    if (widget.pulse && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.pulse && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.label,
        excludeSemantics: true,
        child: Pressable(
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) => Transform.scale(scale: 1 + 0.03 * _c.value, child: child),
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, color: widget.accent),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(widget.label, style: TextStyle(color: widget.accent, fontSize: 17, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
