import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../l10n/strings.dart';
import 'home_widgets.dart';
import 'sfx.dart';

/// Language, theme, music, sound and vibration, in a lively bottom sheet.
Future<void> showSettingsSheet(BuildContext context) {
  Haptics.tap();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _SettingsSheet(),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet();

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: Listenable.merge([
        AppSettings.language,
        AppSettings.themeMode,
        AppSettings.music,
        AppSettings.haptics,
        Sfx.on,
      ]),
      builder: (context, _) => Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [Color(0xFF2A1458), Color(0xFF0D1B3D)]
                : const [Color(0xFF5E35B1), Color(0xFF283593)],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(color: Colors.white54, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
                const SizedBox(height: 12),
                entrance(
                  _enter,
                  0,
                  Row(
                    children: [
                      const _SpinningGear(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr.settings,
                          style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                        ),
                      ),
                      RoundIcon(
                        icon: Icons.close_rounded,
                        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                        onTap: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                entrance(
                  _enter,
                  1,
                  _Group(
                    icon: Icons.translate_rounded,
                    title: tr.language,
                    color: const Color(0xFF26A69A),
                    child: _Options<AppLanguage>(
                      value: AppSettings.language.value,
                      onChanged: (v) => AppSettings.language.value = v,
                      accent: const Color(0xFF00897B),
                      options: [
                        (AppLanguage.system, Icons.smartphone_rounded, tr.phoneDefault),
                        (AppLanguage.en, Icons.abc_rounded, 'English'),
                        (AppLanguage.bn, Icons.text_fields_rounded, 'বাংলা'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                entrance(
                  _enter,
                  2,
                  _Group(
                    icon: Icons.palette_rounded,
                    title: tr.theme,
                    color: const Color(0xFFFFA000),
                    child: _Options<ThemeMode>(
                      value: AppSettings.themeMode.value,
                      onChanged: (v) => AppSettings.themeMode.value = v,
                      accent: const Color(0xFFEF6C00),
                      options: [
                        (ThemeMode.system, Icons.brightness_auto_rounded, tr.themeSystem),
                        (ThemeMode.light, Icons.light_mode_rounded, tr.themeLight),
                        (ThemeMode.dark, Icons.dark_mode_rounded, tr.themeDark),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                entrance(
                  _enter,
                  3,
                  _ToggleTile(
                    icon: Icons.music_note_rounded,
                    label: tr.music,
                    color: const Color(0xFFEC407A),
                    value: AppSettings.music,
                    motion: _Motion.bob,
                  ),
                ),
                const SizedBox(height: 10),
                entrance(
                  _enter,
                  4,
                  _ToggleTile(
                    icon: Icons.volume_up_rounded,
                    label: tr.soundEffects,
                    color: const Color(0xFF42A5F5),
                    value: Sfx.on,
                    motion: _Motion.pulse,
                  ),
                ),
                const SizedBox(height: 10),
                entrance(
                  _enter,
                  5,
                  _ToggleTile(
                    icon: Icons.vibration_rounded,
                    label: tr.vibration,
                    color: const Color(0xFF66BB6A),
                    value: AppSettings.haptics,
                    motion: _Motion.shake,
                  ),
                ),
                const SizedBox(height: 16),
                entrance(_enter, 5, const CreditLine()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A slowly turning gear badge.
class _SpinningGear extends StatefulWidget {
  const _SpinningGear();

  @override
  State<_SpinningGear> createState() => _SpinningGearState();
}

class _SpinningGearState extends State<_SpinningGear> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(colors: [Color(0xFFFFCA28), Color(0xFFFF7043)]),
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [BoxShadow(color: const Color(0xFFFFA726).withValues(alpha: 0.6), blurRadius: 14)],
        ),
        child: RotationTransition(turns: _c, child: const Icon(Icons.settings_rounded, color: Colors.white, size: 30)),
      );
}

/// A frosted card with a coloured badge, a title and its options.
class _Group extends StatelessWidget {
  const _Group({required this.icon, required this.title, required this.color, required this.child});

  final IconData icon;
  final String title;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _Badge(icon: icon, color: color),
                const SizedBox(width: 10),
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.color, this.on = true});

  final IconData icon;
  final Color color;
  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? color : Colors.white.withValues(alpha: 0.15),
          boxShadow: [if (on) BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 12)],
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      );
}

/// Choice tiles in a row; the chosen one pops up white with a tick.
class _Options<T> extends StatelessWidget {
  const _Options({required this.value, required this.onChanged, required this.accent, required this.options});

  final T value;
  final ValueChanged<T> onChanged;
  final Color accent;
  final List<(T, IconData, String)> options;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final (i, (v, icon, label)) in options.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _OptionTile(
                icon: icon,
                label: label,
                selected: v == value,
                accent: accent,
                onTap: () {
                  if (v == value) return;
                  Haptics.tap();
                  onChanged(v);
                },
              ),
            ),
          ],
        ],
      );
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.icon, required this.label, required this.selected, required this.accent, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: AnimatedScale(
            scale: selected ? 1.0 : 0.94,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              height: 74,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: selected ? 1 : 0.35), width: selected ? 2.5 : 1.2),
                boxShadow: [if (selected) BoxShadow(color: Colors.white.withValues(alpha: 0.4), blurRadius: 12)],
              ),
              child: Stack(
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: selected ? accent : Colors.white, size: 26),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: TextStyle(
                              color: selected ? accent : Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 0,
                    child: AnimatedScale(
                      scale: selected ? 1 : 0,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      child: Icon(Icons.check_circle_rounded, color: accent, size: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

enum _Motion { bob, pulse, shake }

/// A big on/off row: its badge glows and moves while on, and tapping
/// anywhere on the row flips the switch.
class _ToggleTile extends StatefulWidget {
  const _ToggleTile({required this.icon, required this.label, required this.color, required this.value, required this.motion});

  final IconData icon;
  final String label;
  final Color color;
  final ValueNotifier<bool> value;
  final _Motion motion;

  @override
  State<_ToggleTile> createState() => _ToggleTileState();
}

class _ToggleTileState extends State<_ToggleTile> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _flip() {
    widget.value.value = !widget.value.value;
    Haptics.tap();
  }

  Widget _moving(Widget badge, bool on) => AnimatedBuilder(
        animation: _c,
        child: badge,
        builder: (context, child) {
          if (!on) return child!;
          final t = _c.value * 2 * pi;
          return switch (widget.motion) {
            _Motion.bob => Transform.translate(offset: Offset(0, -3 * sin(t)), child: child),
            _Motion.pulse => Transform.scale(scale: 1 + 0.08 * sin(t), child: child),
            _Motion.shake => Transform.rotate(angle: _c.value < 0.3 ? 0.18 * sin(t * 10) : 0, child: child),
          };
        },
      );

  @override
  Widget build(BuildContext context) {
    final on = widget.value.value;
    return Semantics(
      toggled: on,
      label: widget.label,
      excludeSemantics: true,
      onTap: _flip,
      child: Pressable(
        onTap: _flip,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: on ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: on ? widget.color.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.25),
              width: on ? 2 : 1.2,
            ),
          ),
          child: Row(
            children: [
              _moving(_Badge(icon: widget.icon, color: widget.color, on: on), on),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: on ? 1 : 0.7),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _Switch(on: on, color: widget.color),
            ],
          ),
        ),
      ),
    );
  }
}

/// A chunky pill switch whose knob slides across with a bounce.
class _Switch extends StatelessWidget {
  const _Switch({required this.on, required this.color});

  final bool on;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 60,
        height: 34,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: on ? color : Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.5),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutBack,
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 4, offset: const Offset(0, 2))],
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                on ? Icons.check_rounded : Icons.close_rounded,
                key: ValueKey(on),
                size: 16,
                color: on ? color : Colors.grey,
              ),
            ),
          ),
        ),
      );
}
