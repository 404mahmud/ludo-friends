import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/app_settings.dart';
import 'package:ludo_friends/engine/engine.dart';
import 'package:ludo_friends/game/local_game_controller.dart';
import 'package:ludo_friends/l10n/strings.dart';

void main() {
  tearDown(() => AppSettings.language.value = AppLanguage.system);

  test('choosing Bangla switches all text, including the game\'s', () {
    AppSettings.language.value = AppLanguage.bn;
    expect(tr.appName, 'লুডু ফ্রেন্ডস');
    expect(tr.players(4), '৪ জন খেলোয়াড়');
    expect(tr.n(2026), '২০২৬');
    expect(tr.ordinal(0), '১ম');

    final g = LocalGameController(playerCount: 2, bots: {PlayerColor.yellow});
    expect(g.nameOf(PlayerColor.yellow), 'হলুদ (কম্পিউটার)');
    expect(g.shortNameOf(PlayerColor.red), 'তুমি');
    g.dispose();
  });

  test('English is used when chosen', () {
    AppSettings.language.value = AppLanguage.en;
    expect(tr.appName, 'Ludo Friends');
    expect(tr.color(PlayerColor.green), 'Green');
  });

  test('every quick chat list has the same number of phrases', () {
    expect(const BnStrings().quickChat, hasLength(const EnStrings().quickChat.length));
  });
}
