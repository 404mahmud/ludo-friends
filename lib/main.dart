import 'package:app_links/app_links.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_config.dart';
import 'online/firestore_room_backend.dart';
import 'online/room.dart';
import 'ui/home_screen.dart';
import 'ui/sfx.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  Sfx.init(); // loads in the background; the game works without it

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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ludo Friends',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: .fromSeed(seedColor: const Color(0xFF5E35B1))),
      home: HomeScreen(onlineBackend: onlineBackend, inviteLinks: inviteLinks),
    );
  }
}
