import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_friends/online/invite.dart';

void main() {
  test('reads the code from both kinds of invite link', () {
    expect(Invite.codeFrom(Uri.parse('https://ludo-friends-6b56e.web.app/join/ABC234')), 'ABC234');
    expect(Invite.codeFrom(Uri.parse('https://ludo-friends-6b56e.web.app/join/abc234/')), 'ABC234');
    expect(Invite.codeFrom(Uri.parse('ludofriends://join/XYZ789')), 'XYZ789');
  });

  test('ignores anything that is not an invite', () {
    expect(Invite.codeFrom(Uri.parse('https://example.com/join/ABC234')), isNull);
    expect(Invite.codeFrom(Uri.parse('https://ludo-friends-6b56e.web.app/')), isNull);
    expect(Invite.codeFrom(Uri.parse('https://ludo-friends-6b56e.web.app/join/SHORT')), isNull);
    expect(Invite.codeFrom(Uri.parse('ludofriends://other/ABC234')), isNull);
  });

  test('the shared message carries a working link', () {
    final text = Invite.shareText('ABC234');
    expect(text, contains('https://ludo-friends-6b56e.web.app/join/ABC234'));
    expect(Invite.codeFrom(Uri.parse(Invite.link('ABC234'))), 'ABC234');
  });
}
