import '../app_settings.dart';
import '../engine/engine.dart';

/// All text the app shows, in the player's language.
Strings get tr => AppSettings.effectiveLanguage == AppLanguage.bn ? const BnStrings() : const EnStrings();

abstract class Strings {
  const Strings();

  /// Writes [n] in this language's digits.
  String n(int n) => '$n';

  // ---- Home ----
  String get appName;
  String get tagline;
  String get playOnPhone;
  String players(int count);
  String get playComputer;
  String opponents(int count);
  String get playOnline;
  String get onlineButton;
  String get onlineNotSetUp;
  String get shareApp;
  String get shareAppSubtitle;
  String get shareAppText;
  String get shareAppFailed;
  String get settings;
  String get language;
  String get phoneDefault;
  String get theme;
  String get themeSystem;
  String get themeLight;
  String get themeDark;
  String get music;
  String get soundEffects;
  String get vibration;
  String get passAndPlay;
  String get vsComputerHint;
  String get onlineHint;

  // ---- Colours, names and ranks ----
  String color(PlayerColor c);
  String ordinal(int index);
  String get you;
  String get computer;
  String get away;
  String get left;
  String get player;
  String youTag(String name);
  String computerName(PlayerColor c);

  // ---- Game ----
  String localTitle(int players);
  String vsComputerTitle(int opponents);
  String get gameWillBeLost;
  String get leaveGame;
  String leaveOnlineBody(String extra);
  String get stay;
  String get quitGame;
  String get leaveForNow;
  String get leave;
  String get home;
  String get playAgain;
  String get youWin;
  String wins(String name);
  String get gameOver;
  String get results;
  String waitingFor(String name);
  String get yourTurn;
  String turnOf(String name);
  String get tapDice;
  String get roll;
  String get tapToken;
  String rolling(String name);
  String get threeSixes;
  String get noMoves;
  String get tokenHome;
  String captured(String name);
  String finished(String name, int rank);
  String leftGame(String name);
  String awayPlayingFor(String name);
  String get couldNotSendMove;
  String get lostConnection;
  String get chat;
  String get sendSticker;
  String get soundOn;
  String get soundOff;
  String get musicOn;
  String get musicOff;
  String get noMessages;
  String get message;
  String get send;
  String get couldNotSend;
  List<String> get quickChat;

  // ---- Online menu and lobby ----
  String get yourName;
  String get enterNameFirst;
  String get somethingWrong;
  String codeLength(int length);
  String get invited;
  String invitedBody(String code);
  String joinGameCode(String code);
  String get startNewGame;
  String get upToFour;
  String get createGame;
  String get or;
  String get joinFriend;
  String get joinGame;
  String gameTitle(String code);
  String comeBackWithCode(String code);
  String get codeCopied;
  String get lobby;
  String get shareThisCode;
  String get copy;
  String get share;
  String playersCount(int have, int max);
  String get waitingForPlayers;
  String get startGame;
  String startWith(int count);
  String get waitingForHost;
  String get waitingForFriend;
  String get hostYou;
  String get host;
  String inviteText(String link, String code);

  // ---- Server errors ----
  String get couldNotCreate;
  String noGameFound(String code);
  String get alreadyStarted;
  String get gameFull;
  String get onlyHostStarts;
  String get waitingForMore;
  // ---- Game picker and Snake Ludo ----
  String get classicLudo;
  String get classicHint;
  String get snakeLudo;
  String get snakeHint;
  String get howToPlay;
  String get play;
  String get onlineClassicOnly;
  String needExact(int count);
  String climbed(String name);
  String bitten(String name);
  String get rollAgain;
  String square(int number);
  String get start;

}

class EnStrings extends Strings {
  const EnStrings();

  @override
  String get appName => 'Ludo Friends';
  @override
  String get tagline => 'Roll, race and capture with friends';
  @override
  String get playOnPhone => 'Play on this phone';
  @override
  String players(int count) => '$count players';
  @override
  String get playComputer => 'Play the computer';
  @override
  String opponents(int count) => count == 1 ? '1 opponent' : '$count opponents';
  @override
  String get playOnline => 'Play online';
  @override
  String get onlineButton => 'Create or join with a code';
  @override
  String get onlineNotSetUp => 'Online play isn\'t set up yet';
  @override
  String get shareApp => 'Share the app';
  @override
  String get shareAppSubtitle => 'Send Ludo Friends to a friend';
  @override
  String get shareAppText => 'Let\'s play Ludo Friends! Install this app, then tap "Play online" and join my game.';
  @override
  String get shareAppFailed => 'Couldn\'t share the app';
  @override
  String get settings => 'Settings';
  @override
  String get language => 'Language';
  @override
  String get phoneDefault => 'Phone default';
  @override
  String get theme => 'Theme';
  @override
  String get themeSystem => 'Phone default';
  @override
  String get themeLight => 'Light';
  @override
  String get themeDark => 'Dark';
  @override
  String get music => 'Background music';
  @override
  String get soundEffects => 'Sound effects';
  @override
  String get vibration => 'Vibration';
  @override
  String get passAndPlay => 'Pass the phone around';
  @override
  String get vsComputerHint => 'Practise against bots';
  @override
  String get onlineHint => 'Friends in other cities, by code or link';

  @override
  String color(PlayerColor c) => switch (c) {
        PlayerColor.green => 'Green',
        PlayerColor.red => 'Red',
        PlayerColor.blue => 'Blue',
        PlayerColor.yellow => 'Yellow',
      };
  @override
  String ordinal(int index) => const ['1st', '2nd', '3rd', '4th'][index];
  @override
  String get you => 'You';
  @override
  String get computer => 'Computer';
  @override
  String get away => 'Away';
  @override
  String get left => 'Left';
  @override
  String get player => 'Player';
  @override
  String youTag(String name) => '$name (you)';
  @override
  String computerName(PlayerColor c) => '${color(c)} (computer)';

  @override
  String localTitle(int players) => '$players-player game';
  @override
  String vsComputerTitle(int opponents) => opponents == 1 ? 'You vs computer' : 'You vs $opponents computers';
  @override
  String get gameWillBeLost => 'This game will be lost.';
  @override
  String get leaveGame => 'Leave game?';
  @override
  String leaveOnlineBody(String extra) => 'Leave for now: the others keep playing and your turns are played '
      'for you until you come back. $extra\n\nQuit: you are out of this game for good.';
  @override
  String get stay => 'Stay';
  @override
  String get quitGame => 'Quit game';
  @override
  String get leaveForNow => 'Leave for now';
  @override
  String get leave => 'Leave';
  @override
  String get home => 'Home';
  @override
  String get playAgain => 'Play again';
  @override
  String get youWin => 'You win!';
  @override
  String wins(String name) => '$name wins!';
  @override
  String get gameOver => 'Game over';
  @override
  String get results => 'Results';
  @override
  String waitingFor(String name) => 'Waiting for $name...';
  @override
  String get yourTurn => 'Your turn';
  @override
  String turnOf(String name) => '$name\'s turn';
  @override
  String get tapDice => 'tap the dice';
  @override
  String get roll => 'ROLL';
  @override
  String get tapToken => 'tap a glowing token';
  @override
  String rolling(String name) => '$name is rolling...';
  @override
  String get threeSixes => 'Three 6s in a row: turn lost';
  @override
  String get noMoves => 'No moves possible';
  @override
  String get tokenHome => 'Token home!';
  @override
  String captured(String name) => '$name captured a token!';
  @override
  String finished(String name, int rank) => '$name finished ${ordinal(rank)}!';
  @override
  String leftGame(String name) => '$name left the game';
  @override
  String awayPlayingFor(String name) => '$name is away: playing for them';
  @override
  String get couldNotSendMove => 'Could not send your move. Check your connection.';
  @override
  String get lostConnection => 'Lost connection to the game';
  @override
  String get chat => 'Chat';
  @override
  String get sendSticker => 'Send a sticker';
  @override
  String get soundOn => 'Sound on';
  @override
  String get soundOff => 'Sound off';
  @override
  String get musicOn => 'Music on';
  @override
  String get musicOff => 'Music off';
  @override
  String get noMessages => 'No messages yet. Say hi!';
  @override
  String get message => 'Message';
  @override
  String get send => 'Send';
  @override
  String get couldNotSend => 'Couldn\'t send. Try again.';
  @override
  List<String> get quickChat => const ['Hurry up!', 'Nice move!', 'Haha 😂', 'One minute', 'Play again?', 'Good game!'];

  @override
  String get yourName => 'Your name';
  @override
  String get enterNameFirst => 'Enter your name first';
  @override
  String get somethingWrong => 'Something went wrong. Check your internet connection.';
  @override
  String codeLength(int length) => 'Codes are $length characters long';
  @override
  String get invited => 'You\'re invited!';
  @override
  String invitedBody(String code) => 'Enter your name above, then join game $code.';
  @override
  String joinGameCode(String code) => 'Join game $code';
  @override
  String get startNewGame => 'Start a new game';
  @override
  String get upToFour => 'Up to 4 players';
  @override
  String get createGame => 'Create game & get a code';
  @override
  String get or => 'or';
  @override
  String get joinFriend => 'Join a friend\'s game';
  @override
  String get joinGame => 'Join game';
  @override
  String gameTitle(String code) => 'Game $code';
  @override
  String comeBackWithCode(String code) => 'You can come back to this game by joining with code $code.';
  @override
  String get codeCopied => 'Code copied';
  @override
  String get lobby => 'Game lobby';
  @override
  String get shareThisCode => 'Share this code with your friends';
  @override
  String get copy => 'Copy';
  @override
  String get share => 'Share';
  @override
  String playersCount(int have, int max) => 'Players ($have/$max)';
  @override
  String get waitingForPlayers => 'Waiting for players...';
  @override
  String get startGame => 'Start game';
  @override
  String startWith(int count) => 'Start with $count players';
  @override
  String get waitingForHost => 'Waiting for the host to start the game...';
  @override
  String get waitingForFriend => 'Waiting for a friend...';
  @override
  String get hostYou => 'host · you';
  @override
  String get host => 'host';
  @override
  String inviteText(String link, String code) => 'Play Ludo with me! Tap to join my game:\n$link\n\n'
      'Or open Ludo Friends, tap "Play online" and enter code $code';

  @override
  String get couldNotCreate => 'Could not create a room. Please try again.';
  @override
  String noGameFound(String code) => 'No game found with code $code';
  @override
  String get alreadyStarted => 'That game has already started';
  @override
  String get gameFull => 'That game is full';
  @override
  String get onlyHostStarts => 'Only the host can start the game';
  @override
  String get waitingForMore => 'Waiting for more players';
  @override
  String get classicLudo => 'Classic Ludo';
  @override
  String get classicHint => 'Race your four tokens home';
  @override
  String get snakeLudo => 'Snake Ludo';
  @override
  String get snakeHint => 'Climb ladders, dodge snakes, reach 100';
  @override
  String get howToPlay => 'How do you want to play?';
  @override
  String get play => 'Play';
  @override
  String get onlineClassicOnly => 'Online play is for Classic Ludo for now';
  @override
  String needExact(int count) => 'Need exactly $count to reach 100';
  @override
  String climbed(String name) => '$name climbed a ladder!';
  @override
  String bitten(String name) => 'A snake bit $name!';
  @override
  String get rollAgain => 'Six! Roll again';
  @override
  String square(int number) => 'Square $number';
  @override
  String get start => 'Start';

}

class BnStrings extends Strings {
  const BnStrings();

  static const _digits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

  @override
  String n(int n) => '$n'.split('').map((d) => int.tryParse(d) == null ? d : _digits[int.parse(d)]).join();

  @override
  String get appName => 'লুডু ফ্রেন্ডস';
  @override
  String get tagline => 'বন্ধুদের সাথে চালো, দৌড়াও, কাটো!';
  @override
  String get playOnPhone => 'এই ফোনে খেলো';
  @override
  String players(int count) => '${n(count)} জন খেলোয়াড়';
  @override
  String get playComputer => 'কম্পিউটারের সাথে খেলো';
  @override
  String opponents(int count) => '${n(count)} প্রতিপক্ষ';
  @override
  String get playOnline => 'অনলাইনে খেলো';
  @override
  String get onlineButton => 'কোড দিয়ে গেম খোলো বা যোগ দাও';
  @override
  String get onlineNotSetUp => 'অনলাইন খেলা এখনো চালু হয়নি';
  @override
  String get shareApp => 'অ্যাপ শেয়ার করো';
  @override
  String get shareAppSubtitle => 'বন্ধুকে লুডু ফ্রেন্ডস পাঠাও';
  @override
  String get shareAppText => 'চলো লুডু খেলি! অ্যাপটা ইনস্টল করো, তারপর "অনলাইনে খেলো" চেপে আমার গেমে যোগ দাও।';
  @override
  String get shareAppFailed => 'অ্যাপ শেয়ার করা গেল না';
  @override
  String get settings => 'সেটিংস';
  @override
  String get language => 'ভাষা';
  @override
  String get phoneDefault => 'ফোনের ভাষা';
  @override
  String get theme => 'থিম';
  @override
  String get themeSystem => 'ফোনের মতো';
  @override
  String get themeLight => 'লাইট';
  @override
  String get themeDark => 'ডার্ক';
  @override
  String get music => 'ব্যাকগ্রাউন্ড মিউজিক';
  @override
  String get soundEffects => 'সাউন্ড ইফেক্ট';
  @override
  String get vibration => 'ভাইব্রেশন';
  @override
  String get passAndPlay => 'একই ফোনে পালা করে খেলো';
  @override
  String get vsComputerHint => 'কম্পিউটারের সাথে অনুশীলন';
  @override
  String get onlineHint => 'দূরের বন্ধুদের সাথে, কোড বা লিংক দিয়ে';

  @override
  String color(PlayerColor c) => switch (c) {
        PlayerColor.green => 'সবুজ',
        PlayerColor.red => 'লাল',
        PlayerColor.blue => 'নীল',
        PlayerColor.yellow => 'হলুদ',
      };
  @override
  String ordinal(int index) => const ['১ম', '২য়', '৩য়', '৪র্থ'][index];
  @override
  String get you => 'তুমি';
  @override
  String get computer => 'কম্পিউটার';
  @override
  String get away => 'অনুপস্থিত';
  @override
  String get left => 'চলে গেছে';
  @override
  String get player => 'খেলোয়াড়';
  @override
  String youTag(String name) => '$name (তুমি)';
  @override
  String computerName(PlayerColor c) => '${color(c)} (কম্পিউটার)';

  @override
  String localTitle(int players) => '${n(players)} জনের খেলা';
  @override
  String vsComputerTitle(int opponents) =>
      opponents == 1 ? 'তুমি বনাম কম্পিউটার' : 'তুমি বনাম ${n(opponents)} কম্পিউটার';
  @override
  String get gameWillBeLost => 'এই খেলাটা হারিয়ে যাবে।';
  @override
  String get leaveGame => 'খেলা ছেড়ে যাবে?';
  @override
  String leaveOnlineBody(String extra) => 'আপাতত যাও: বাকিরা খেলতে থাকবে, তুমি ফেরা পর্যন্ত তোমার চাল '
      'স্বয়ংক্রিয়ভাবে খেলা হবে। $extra\n\nছেড়ে দাও: এই খেলা থেকে তুমি পুরোপুরি বাদ।';
  @override
  String get stay => 'থাকো';
  @override
  String get quitGame => 'ছেড়ে দাও';
  @override
  String get leaveForNow => 'আপাতত যাও';
  @override
  String get leave => 'চলে যাও';
  @override
  String get home => 'হোম';
  @override
  String get playAgain => 'আবার খেলো';
  @override
  String get youWin => 'তুমি জিতেছো!';
  @override
  String wins(String name) => '$name জিতেছে!';
  @override
  String get gameOver => 'খেলা শেষ';
  @override
  String get results => 'ফলাফল';
  @override
  String waitingFor(String name) => '$name-এর জন্য অপেক্ষা...';
  @override
  String get yourTurn => 'তোমার চাল';
  @override
  String turnOf(String name) => '$name-এর চাল';
  @override
  String get tapDice => 'ছক্কা চাপো';
  @override
  String get roll => 'চালো';
  @override
  String get tapToken => 'জ্বলজ্বলে গুটি চাপো';
  @override
  String rolling(String name) => '$name ছক্কা চালছে...';
  @override
  String get threeSixes => 'পরপর তিনটা ৬: চাল বাতিল';
  @override
  String get noMoves => 'কোনো চাল নেই';
  @override
  String get tokenHome => 'গুটি ঘরে পৌঁছেছে!';
  @override
  String captured(String name) => '$name একটা গুটি কেটেছে!';
  @override
  String finished(String name, int rank) => '$name ${ordinal(rank)} হয়েছে!';
  @override
  String leftGame(String name) => '$name খেলা ছেড়ে গেছে';
  @override
  String awayPlayingFor(String name) => '$name অনুপস্থিত: তার হয়ে খেলা হচ্ছে';
  @override
  String get couldNotSendMove => 'তোমার চাল পাঠানো গেল না। ইন্টারনেট দেখো।';
  @override
  String get lostConnection => 'খেলার সাথে সংযোগ বিচ্ছিন্ন';
  @override
  String get chat => 'চ্যাট';
  @override
  String get sendSticker => 'স্টিকার পাঠাও';
  @override
  String get soundOn => 'সাউন্ড চালু';
  @override
  String get soundOff => 'সাউন্ড বন্ধ';
  @override
  String get musicOn => 'মিউজিক চালু';
  @override
  String get musicOff => 'মিউজিক বন্ধ';
  @override
  String get noMessages => 'এখনো কোনো মেসেজ নেই। হাই বলো!';
  @override
  String get message => 'মেসেজ';
  @override
  String get send => 'পাঠাও';
  @override
  String get couldNotSend => 'পাঠানো গেল না। আবার চেষ্টা করো।';
  @override
  List<String> get quickChat => const ['তাড়াতাড়ি খেলো!', 'ভালো চাল!', 'হাহাহা 😂', 'এক মিনিট', 'আবার খেলবা?', 'দারুণ খেলা!'];

  @override
  String get yourName => 'তোমার নাম';
  @override
  String get enterNameFirst => 'আগে তোমার নাম লেখো';
  @override
  String get somethingWrong => 'কিছু একটা সমস্যা হয়েছে। ইন্টারনেট সংযোগ দেখো।';
  @override
  String codeLength(int length) => 'কোড ${n(length)} অক্ষরের হয়';
  @override
  String get invited => 'তোমাকে আমন্ত্রণ জানানো হয়েছে!';
  @override
  String invitedBody(String code) => 'উপরে তোমার নাম লেখো, তারপর $code গেমে যোগ দাও।';
  @override
  String joinGameCode(String code) => '$code গেমে যোগ দাও';
  @override
  String get startNewGame => 'নতুন খেলা শুরু করো';
  @override
  String get upToFour => '৪ জন পর্যন্ত';
  @override
  String get createGame => 'গেম খোলো ও কোড নাও';
  @override
  String get or => 'অথবা';
  @override
  String get joinFriend => 'বন্ধুর গেমে যোগ দাও';
  @override
  String get joinGame => 'যোগ দাও';
  @override
  String gameTitle(String code) => 'গেম $code';
  @override
  String comeBackWithCode(String code) => '$code কোড দিয়ে যোগ দিয়ে তুমি এই খেলায় ফিরতে পারবে।';
  @override
  String get codeCopied => 'কোড কপি হয়েছে';
  @override
  String get lobby => 'গেম লবি';
  @override
  String get shareThisCode => 'কোডটা বন্ধুদের পাঠাও';
  @override
  String get copy => 'কপি';
  @override
  String get share => 'শেয়ার';
  @override
  String playersCount(int have, int max) => 'খেলোয়াড় (${n(have)}/${n(max)})';
  @override
  String get waitingForPlayers => 'খেলোয়াড়দের জন্য অপেক্ষা...';
  @override
  String get startGame => 'খেলা শুরু করো';
  @override
  String startWith(int count) => '${n(count)} জন নিয়ে শুরু করো';
  @override
  String get waitingForHost => 'হোস্ট খেলা শুরু করার অপেক্ষায়...';
  @override
  String get waitingForFriend => 'বন্ধুর জন্য অপেক্ষা...';
  @override
  String get hostYou => 'হোস্ট · তুমি';
  @override
  String get host => 'হোস্ট';
  @override
  String inviteText(String link, String code) => 'চলো লুডু খেলি! আমার গেমে যোগ দিতে চাপো:\n$link\n\n'
      'অথবা লুডু ফ্রেন্ডস খুলে "অনলাইনে খেলো" চাপো আর কোড $code দাও';

  @override
  String get couldNotCreate => 'রুম খোলা গেল না। আবার চেষ্টা করো।';
  @override
  String noGameFound(String code) => '$code কোডের কোনো গেম পাওয়া যায়নি';
  @override
  String get alreadyStarted => 'ওই খেলা আগেই শুরু হয়ে গেছে';
  @override
  String get gameFull => 'ওই খেলায় আর জায়গা নেই';
  @override
  String get onlyHostStarts => 'শুধু হোস্ট খেলা শুরু করতে পারে';
  @override
  String get waitingForMore => 'আরও খেলোয়াড়ের অপেক্ষা';

  @override
  String get classicLudo => 'ক্লাসিক লুডু';
  @override
  String get classicHint => 'চারটে গুটি ঘরে তোলো';
  @override
  String get snakeLudo => 'সাপ লুডু';
  @override
  String get snakeHint => 'মই বেয়ে ওঠো, সাপ এড়াও, ১০০-তে পৌঁছাও';
  @override
  String get howToPlay => 'কীভাবে খেলবে?';
  @override
  String get play => 'খেলো';
  @override
  String get onlineClassicOnly => 'অনলাইনে এখন শুধু ক্লাসিক লুডু খেলা যায়';
  @override
  String needExact(int count) => '১০০-তে যেতে ঠিক ${n(count)} লাগবে';
  @override
  String climbed(String name) => '$name মই বেয়ে উঠল!';
  @override
  String bitten(String name) => '$name-কে সাপে কাটল!';
  @override
  String get rollAgain => 'ছক্কা! আবার চালো';
  @override
  String square(int number) => 'ঘর ${n(number)}';
  @override
  String get start => 'শুরু';
}
