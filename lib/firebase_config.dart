import 'package:firebase_core/firebase_core.dart';

/// Firebase settings for the Android app, copied from the project's
/// google-services.json. These identify the project to Firebase; they are
/// not secrets (access is controlled by firestore.rules). Set to null to
/// turn online play off.
abstract final class FirebaseConfig {
  // ignore: unnecessary_nullable_for_final_variable_declarations
  static const FirebaseOptions? android = FirebaseOptions(
    apiKey: 'AIzaSyDrGh8k9lVwHu8oZD0b7MEaYvxH3NFpbBg',
    appId: '1:483227744013:android:42bc35c06cc3ab3b68a244',
    messagingSenderId: '483227744013',
    projectId: 'ludo-friends-6b56e',
    storageBucket: 'ludo-friends-6b56e.firebasestorage.app',
  );
}
