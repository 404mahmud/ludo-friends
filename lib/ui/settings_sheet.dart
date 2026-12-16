import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../l10n/strings.dart';
import 'sfx.dart';

/// Language, theme, music, sound and vibration, in a bottom sheet.
Future<void> showSettingsSheet(BuildContext context) {
  Haptics.tap();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => const _SettingsSheet(),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        AppSettings.language,
        AppSettings.themeMode,
        AppSettings.music,
        AppSettings.haptics,
        Sfx.on,
      ]),
      builder: (context, _) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr.settings, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Text(tr.language, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<AppLanguage>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: AppLanguage.system, label: Text(tr.phoneDefault)),
                  const ButtonSegment(value: AppLanguage.en, label: Text('English')),
                  const ButtonSegment(value: AppLanguage.bn, label: Text('বাংলা')),
                ],
                selected: {AppSettings.language.value},
                onSelectionChanged: (s) {
                  Haptics.tap();
                  AppSettings.language.value = s.first;
                },
              ),
              const SizedBox(height: 16),
              Text(tr.theme, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: ThemeMode.system, icon: const Icon(Icons.brightness_auto), label: Text(tr.themeSystem)),
                  ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode), label: Text(tr.themeLight)),
                  ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode), label: Text(tr.themeDark)),
                ],
                selected: {AppSettings.themeMode.value},
                onSelectionChanged: (s) {
                  Haptics.tap();
                  AppSettings.themeMode.value = s.first;
                },
              ),
              const SizedBox(height: 8),
              _Toggle(icon: Icons.music_note, label: tr.music, value: AppSettings.music),
              _Toggle(icon: Icons.volume_up, label: tr.soundEffects, value: Sfx.on),
              _Toggle(icon: Icons.vibration, label: tr.vibration, value: AppSettings.haptics),
            ],
          ),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final ValueNotifier<bool> value;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: Icon(icon),
        title: Text(label),
        value: value.value,
        onChanged: (v) {
          value.value = v;
          Haptics.tap();
        },
      );
}
