import 'package:app_links/app_links.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_settings.dart';
import 'firebase_config.dart';
import 'l10n/strings.dart';
import 'online/firestore_room_backend.dart';
import 'online/room.dart';
import 'ui/home_screen.dart';
import 'ui/music.dart';
import 'ui/sfx.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await AppSettings.load();
  Sfx.init(); // loads in the background; the game works without it
  Music.init();

  RoomBackend? backend;
  final options = FirebaseConfig.android;
  if (options != null) {
    try {
      await Firebase.initializeApp(options: options);
      backend = FirestoreRoomBackend();
    } catch (e) {
      debugPrint('Firebase failed to start, online play disabled: $e');
    }
  }
  runApp(LudoApp(onlineBackend: backend, inviteLinks: AppLinks().uriLinkStream));
}

class LudoApp extends StatelessWidget {
  const LudoApp({super.key, this.onlineBackend, this.inviteLinks});

  /// Null when online play isn't available.
  final RoomBackend? onlineBackend;

  /// Links that open the app, including the one it was started with.
  final Stream<Uri>? inviteLinks;

  static ThemeData themeFor(Brightness b) => ThemeData(
        colorScheme: .fromSeed(seedColor: const Color(0xFF5E35B1), brightness: b),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppSettings.language, AppSettings.themeMode]),
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (_) => tr.appName,
        debugShowCheckedModeBanner: false,
        theme: themeFor(Brightness.light),
        darkTheme: themeFor(Brightness.dark),
        themeMode: AppSettings.themeMode.value,
        locale: AppSettings.locale,
        supportedLocales: const [Locale('en'), Locale('bn')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: HomeScreen(onlineBackend: onlineBackend, inviteLinks: inviteLinks),
      ),
    );
  }
}
