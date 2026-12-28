import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/app_settings.dart';
import 'package:ludo_friends/main.dart';
import 'package:ludo_friends/online/room.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ludo_friends/ui/board_view.dart';
import 'package:ludo_friends/ui/dice_view.dart';
import 'package:ludo_friends/ui/lobby_screen.dart';
import 'package:ludo_friends/ui/online_menu_screen.dart';
import 'package:ludo_friends/snakes/snakes_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'online/fake_room_backend.dart';

Future<void> pumpFor(WidgetTester tester, Duration total) async {
  for (var t = Duration.zero; t < total; t += const Duration(milliseconds: 100)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Waits for the home screen's cards to slide in, opens [game], then
/// scrolls to [label] on the next page and taps it.
Future<void> tapOnHome(WidgetTester tester, String label, {String game = 'Classic Ludo'}) async {
  await pumpFor(tester, const Duration(milliseconds: 1500));
  await tester.tap(find.text(game));
  await pumpFor(tester, const Duration(milliseconds: 1500));
  await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).last);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(find.text(label));
}

void main() {
  testWidgets('home screen starts a 2-player local game', (tester) async {
    await tester.pumpWidget(const LudoApp());
    expect(find.text('Ludo Friends'), findsOneWidget);

    await tapOnHome(tester, '2 players');
    await pumpFor(tester, const Duration(seconds: 1));

    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('Red'), findsOneWidget);
    expect(find.text('Yellow'), findsOneWidget);
    expect(find.text('Green'), findsNothing);
    expect(find.text('Red\'s turn: tap the dice'), findsOneWidget);

    // Roll: the dice tumbles, then the turn resolves one way or another.
    await tester.tap(find.byType(DiceView));
    await tester.pump();
    expect(find.text('Red is rolling...'), findsOneWidget);
    await pumpFor(tester, const Duration(seconds: 4));
    expect(find.text('Red is rolling...'), findsNothing);
  });

  testWidgets('home screen starts a 3-player Snake Ludo game', (tester) async {
    await tester.pumpWidget(const LudoApp());
    await tapOnHome(tester, '3 players', game: 'Snake Ludo');
    await pumpFor(tester, const Duration(seconds: 1));

    expect(find.byType(SnakesScreen), findsOneWidget);
    expect(find.text('Start'), findsNWidgets(3));
    expect(find.text('Red\'s turn: tap the dice'), findsOneWidget);

    await tester.tap(find.byType(DiceView));
    await tester.pump();
    expect(find.text('Red is rolling...'), findsOneWidget);
    await pumpFor(tester, const Duration(seconds: 5));
    expect(find.text('Red is rolling...'), findsNothing);
  });

  testWidgets('online button explains when Firebase is not set up', (tester) async {
    await tester.pumpWidget(const LudoApp());
    await tapOnHome(tester, 'Create or join with a code');
    await tester.pump();
    expect(find.text('Online play isn\'t set up yet'), findsOneWidget);
  });

  testWidgets('creating an online game shows the lobby with its code', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final server = FakeServer();
    await tester.pumpWidget(LudoApp(onlineBackend: server.phone('alice')));

    await tapOnHome(tester, 'Create or join with a code');
    await pumpFor(tester, const Duration(seconds: 1));
    expect(find.byType(OnlineMenuScreen), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Your name'), 'Alice');
    await tester.ensureVisible(find.text('Create game & get a code'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    await tester.tap(find.text('Create game & get a code'));
    await pumpFor(tester, const Duration(seconds: 1));

    expect(find.byType(LobbyScreen), findsOneWidget);
    final code = server.rooms.keys.single;
    expect(find.text(code), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Waiting for players...'), findsOneWidget);

    // A friend joins from another phone: the host can now start.
    await server.phone('bob').joinRoom(code, name: 'Bob');
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('Bob'), findsOneWidget);
    await tester.tap(find.text('Start game'));
    await pumpFor(tester, const Duration(seconds: 1));

    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('Your turn: tap the dice'), findsOneWidget);
  });

  testWidgets('Snake Ludo online creates a 4-player Snake Ludo room', (tester) async {
    SharedPreferences.setMockInitialValues({'playerName': 'Alice'});
    final server = FakeServer();
    await tester.pumpWidget(LudoApp(onlineBackend: server.phone('alice')));

    await tapOnHome(tester, 'Create or join with a code', game: 'Snake Ludo');
    await pumpFor(tester, const Duration(seconds: 2));
    expect(find.text('Snake Ludo'), findsOneWidget);

    await tester.ensureVisible(find.text('Up to 4 players'));
    await tester.pump();
    await tester.tap(find.text('Up to 4 players'));
    await tester.ensureVisible(find.text('Create game & get a code'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    await tester.tap(find.text('Create game & get a code'));
    await pumpFor(tester, const Duration(seconds: 1));

    final room = server.rooms.values.single;
    expect(room.game, GameKind.snakes);
    expect(room.maxPlayers, 4);
    expect(find.byType(LobbyScreen), findsOneWidget);
    expect(find.text('Snake Ludo'), findsOneWidget);
  });

  testWidgets('the credit is at the bottom of the home screen and the settings', (tester) async {
    await tester.pumpWidget(const LudoApp());
    await pumpFor(tester, const Duration(milliseconds: 1500));
    await tester.scrollUntilVisible(find.text('Experimented by 53Z4N'), 200, scrollable: find.byType(Scrollable).last);
    await tester.scrollUntilVisible(find.byTooltip('Settings'), -200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byTooltip('Settings'));
    await pumpFor(tester, const Duration(milliseconds: 1500));
    await tester.ensureVisible(find.text('Experimented by 53Z4N').last);
    expect(find.text('Experimented by 53Z4N').hitTestable(), findsOneWidget);
  });

  testWidgets('settings: tap a row to switch music off, tap a tile to change language', (tester) async {
    addTearDown(() {
      AppSettings.music.value = true;
      AppSettings.language.value = AppLanguage.system;
    });
    await tester.pumpWidget(const LudoApp());
    await pumpFor(tester, const Duration(milliseconds: 1500));
    await tester.tap(find.byTooltip('Settings'));
    await pumpFor(tester, const Duration(seconds: 1));

    expect(find.text('Settings'), findsWidgets);
    await tester.tap(find.text('Background music'));
    await tester.pump();
    expect(AppSettings.music.value, isFalse);

    await tester.tap(find.text('বাংলা'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(AppSettings.language.value, AppLanguage.bn);
    expect(find.text('ব্যাকগ্রাউন্ড মিউজিক'), findsOneWidget);
  });
}
