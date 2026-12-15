import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/main.dart';
import 'package:ludo_friends/ui/board_view.dart';
import 'package:ludo_friends/ui/dice_view.dart';

void main() {
  testWidgets('home screen starts a 2-player game', (tester) async {
    await tester.pumpWidget(const LudoApp());
    expect(find.text('Ludo Friends'), findsOneWidget);

    await tester.tap(find.text('2 players'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('Red'), findsOneWidget);
    expect(find.text('Yellow'), findsOneWidget);
    expect(find.text('Green'), findsNothing);
    expect(find.text('Red\'s turn: tap the dice'), findsOneWidget);

    // Roll: the dice tumbles, then the turn resolves one way or another.
    await tester.tap(find.byType(DiceView));
    await tester.pump();
    expect(find.text('Rolling...'), findsOneWidget);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Rolling...'), findsNothing);
  });
}
