<p align="center">
  <img src="store/icon-512.png" width="96" alt="Ludo Friends icon">
</p>

<h1 align="center">Ludo Friends</h1>

<p align="center">
  A free Android game with Classic Ludo and Snake Ludo. Play online with friends in other cities, on one phone, or against the computer.
</p>

<p align="center">
  <a href="#what-it-does"><b>What it does</b></a> ·
  <a href="#install"><b>Install</b></a> ·
  <a href="#how-to-play"><b>How to play</b></a> ·
  <a href="#build-it-yourself"><b>Build it yourself</b></a> ·
  <a href="#for-developers"><b>For developers</b></a>
</p>

---

## What it does

- **Two games:** Classic Ludo, and Snake Ludo (snakes and ladders)
- **Online with friends:** create a game and share its code or link, for 2 to 4 players
- **On one phone:** pass it around, or play against the computer
- **Chat and stickers** in online games, including Bangla stickers
- **Nobody holds up the game:** if a player is away for 30 seconds, another phone plays their turn. They can come back with the same code
- **English and Bangla**, with light and dark themes
- **3D dice**, music, sound effects and vibration, each of which can be turned off

## Install

You need a phone with Android 7.0 or newer. The game isn't on Google Play, so you install it from a file.

1. **Download it on your phone:** [**LudoFriends.apk**](https://github.com/404mahmud/ludo-friends/releases/latest/download/LudoFriends.apk) (latest version, about 56 MB). Older versions are on the [Releases page](https://github.com/404mahmud/ludo-friends/releases).
2. **Open the file.** If Android asks, allow your browser to install apps from this source.
3. **Tap Install**, then open Ludo Friends.

To update, install the newer file over the old one.

## How to play

| | Classic Ludo | Snake Ludo |
|---|---|---|
| **To start** | Roll a 6 to bring a token out | Roll a 1 to come onto the board |
| **Rolling a 6** | Roll again | No extra roll |
| **To win** | Bring all four tokens home | Be the first to land exactly on 100 |

To play online, choose a game, then **Play online**. One player creates the game and shares the code. The others enter it, or open the link.

## Build it yourself

You need [Flutter](https://docs.flutter.dev/get-started/install) and the Android SDK.

```
flutter pub get
flutter build apk --release
```

The app is saved as `build/app/outputs/flutter-apk/app-release.apk`. Without a signing key of your own, it is signed with Flutter's debug key.

<details>
<summary><b>Using your own Firebase project for online play</b></summary>

If you publish your own version, please use your own Firebase project:

1. Create a project in the [Firebase console](https://console.firebase.google.com), and add an Android app to it.
2. Turn on **Anonymous** sign-in under Authentication, and create a Firestore database.
3. Put your project's values in `lib/firebase_config.dart`. Set `android` to `null` to turn online play off.
4. Publish `firestore.rules` under Firestore → Rules.

The values in `lib/firebase_config.dart` identify the project and are not secret. The Firestore rules control who can read and change a game.

</details>

## For developers

| Path | What it does |
|---|---|
| `lib/engine/` | Classic Ludo rules |
| `lib/snakes/` | Snake Ludo rules, board and screens |
| `lib/game/` | Runs a Classic Ludo game, plus the online chat and stickers |
| `lib/online/` | Online rooms, stored in Firestore |
| `lib/ui/` | Screens, board, dice and sounds |
| `lib/l10n/` | English and Bangla text |
| `firestore.rules` | Who can read and change an online game |
| `hosting/` | Web page that opens invite links |
| `test/` | Automated tests |

Run the tests with `flutter test`. They don't need Firebase.

## Licence

The code is under the [MIT licence](LICENSE). You are free to use, change and share it, as long as you keep the copyright notice.

The licence does not cover the photos in `assets/yards/` or the sound `assets/sounds/dice.mp3`. Please replace them with your own if you reuse this project.
