import 'package:dgputt/models/game.dart';
import 'package:dgputt/screens/putt/games/fifty.dart';
import 'package:dgputt/screens/putt/games/froysa.dart';
import 'package:dgputt/screens/putt/games/hundred.dart';
import 'package:dgputt/screens/putt/games/jyly.dart';
import 'package:dgputt/screens/putt/games/cornhole.dart';
import 'package:dgputt/screens/putt/games/runsjo.dart';
import 'package:dgputt/screens/putt/games/shuffle.dart';
import 'package:dgputt/screens/putt/games/aim.dart';
import 'package:dgputt/screens/putt/games/stormputt.dart';
import 'package:dgputt/screens/putt/games/streak.dart';
import 'package:dgputt/screens/putt/games/survival.dart';
import 'package:dgputt/screens/putt/games/twenty.dart';
import 'package:dgputt/screens/putting_lab/putting_lab_screen.dart';
import 'package:dgputt/utils/show_subscribe_bodysheet.dart';
import 'package:dgputt/utils/navigator_key.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreenProvider extends ChangeNotifier {
  List<Game> get games {
    return _games;
  }
}

dynamic onPress(bool free, Widget game, String screenName) async {
  if (free) {
    await Future.delayed(const Duration(milliseconds: 300));
    navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => game));
    await FirebaseAnalytics.instance.logScreenView(
      screenClass: 'Game',
      screenName: screenName,
    );
  } else {
    final context = navigatorKey.currentContext;
    if (context != null) showSubscribebodySheet(context);
  }
}

final List<Game> _games = [
  Game(
    title: 'StormPutt',
    subtitle: '36 putts from various distances.\n6 putters',
    dbString: 'stormputt',
    short: 'sp',
    description: [
      "Start from the shortest distance to the target.",
      "Take 6 putts and record the number of successful hits.",
      "Continue moving to the next distance until you have completed a total of 36 putts.",
    ],
    putters: '6',
    icon: Icons.thunderstorm,
    time: 2,
    game: const Stormputt(),
    free: true,
  ),
  Game(
    title: 'Twenty',
    subtitle: '20 putts from a chosen distance.\n5 putters',
    dbString: 'twenty',
    short: '20',
    description: [
      "Select a desired distance to the target.",
      "Take 5 putts and record the number of successful hits.",
      "Repeat this process until you have completed a total of 20 putts.",
    ],
    putters: '5',
    icon: Icons.data_saver_off,
    time: 1,
    game: const Twenty(),
    free: true,
  ),
  Game(
    title: 'Fifty',
    subtitle: '50 putts from a chosen distance.\n5 putters',
    dbString: 'fifty',
    short: '50',
    description: [
      "Select a desired distance to the target.",
      "Take 5 putts and record the number of successful hits.",
      "Repeat this process until you have completed a total of 50 putts.",
    ],
    putters: '5',
    icon: Icons.donut_large,
    time: 2,
    game: const Fifty(),
    free: true,
  ),
  Game(
    title: 'JYLY',
    subtitle: '100 putts from various distances.\n5 putters',
    dbString: 'jyly',
    short: 'jyly',
    description: [
      "Begin from the longest distance to the target.",
      "Take 5 putts and record the number of successful hits.",
      "Adjust the next distance based on your hits: 0 hits = shortest distance, 5 hits = longest distance.",
      "Repeat this process until you have completed a total of 100 putts.",
      "dgputt will calculate your score after each set of 5 putts and tell to you which distance to putt from next.",
      "Scoring in JYLY is based on number of hits multiplied by distance in meters.",
    ],
    putters: '5',
    icon: Icons.diamond,
    time: 3,
    game: const Jyly(),
    free: true,
  ),
  Game(
    title: 'Frøysa',
    subtitle: '100 putts from various distances.\n5 putters',
    dbString: 'froysa',
    short: 'froysa',
    description: [
      "Begin from the closest distance to the target.",
      "Take 5 putts and record the number of successful hits.",
      "Repeat this process for the next three distances, completing 5 sets in total, for a total of 100 putts.",
      "Aim to get as close to the top score of 100 as possible.",
    ],
    putters: '5',
    icon: Icons.light,
    time: 3,
    game: const Froysa(),
    free: true,
  ),
  Game(
    title: 'Hundred',
    subtitle: '100 hits from a chosen distance.\n5 putters',
    dbString: 'hundred',
    short: '100',
    description: [
      "Select your preferred distance to the target.",
      "Take 5 putts and record the number of successful hits (take 1 putt when you have more than 95 hits).",
      "Repeat this process until you have achieved a total of 100 hits.",
    ],
    putters: '5',
    icon: Icons.money,
    time: 3,
    game: const Hundred(),
    free: false,
  ),
  Game(
    title: 'Runsjø',
    subtitle: 'Climb up and down the ladder.\n2 putters',
    dbString: 'runsjo',
    short: 'runsjo',
    description: [
      "Select a range of distances to the target.",
      "Take 2 putts and record the number of successful hits.",
      "Your goal is to move from the shortest to the longest distance (going up) and back down in less than 100 putts.",
      "If you hit both putts (2 hits) while going up, move to the next distance further from the target.",
      "If you miss both putts (0 hits) while going up, move to the next distance closer to the target.",
      "Reverse this process while going down (from longest to shortest distance).",
      "If you hit 1 putt, stay at the same distance.",
      "The round is completed if you successfully go up and down the range or after 100 putts.",
    ],
    putters: '2',
    icon: Icons.deblur,
    time: 3,
    game: const Runsjo(),
    free: false,
  ),
  Game(
    title: 'Shuffle',
    subtitle: '18 or 36 putts from various distances.\n1 putter',
    dbString: 'shuffle',
    short: 'shuffle',
    description: [
      "Select the number of putts and a range of distances to the target.",
      "Take 1 putt from each distance and record whether it's a hit or miss.",
      "You will putt from each distance an equal number of times.",
      "Repeat this process until you have completed either 18 or 36 putts.",
    ],
    putters: '1',
    icon: Icons.shuffle,
    time: 2,
    game: const Shuffle(),
    free: false,
  ),
  Game(
    title: 'Survival',
    subtitle: 'How far can you go before you run out of lives?',
    dbString: 'survival',
    short: 'survival',
    description: [
      "Select game mode and number of lives/discs.",
      "In classic survival you putt once from each distance. In Rienk mode you putt with all remaining discs from each distance. Record number of hits.",
      "Each miss results in losing 1 life/disc.",
      "Proceed to the next distance farther from the basket. Your goal is to go as far as possible before losing all lives/discs.",
      "Your score is calculated as made putting stations + remaining lives.",
      "See if you can reach the top distance with any lives left.",
    ],
    putters: '1',
    icon: Icons.monitor_heart,
    time: 1,
    game: const Survival(),
    free: false,
  ),
  Game(
    title: 'Cornhole',
    subtitle: 'Match play to 11 points.\\n2 putters',
    dbString: 'cornhole',
    short: 'cornhole',
    description: [
      "Choose a distance (6, 8 or 10 meters).",
      "Select your opponent persona.",
      "Each sequence both players putt twice.",
      "0 hits = 0 points, 1 hit = 1 point, 2 hits = 3 points.",
      "First to 11 points wins.",
    ],
    putters: '2',
    icon: Icons.sports_esports,
    time: 2,
    game: const Cornhole(),
    free: false,
  ),
  Game(
    title: 'Streak',
    subtitle: 'How many consecutive hits can you make?\n5 putters',
    dbString: 'streak',
    short: 'streak',
    description: [
      "Select your preferred distance to the target.",
      "Take 5 putts and record the number of successful hits.",
      "The game ends immediately when you miss, stop putting and record number of hits before the miss.",
      "Your score is the total number of hits before you missed.",
      "Your personal best is your longest streak.",
    ],
    putters: '5',
    icon: Icons.local_fire_department,
    time: 1,
    game: const Streak(),
    free: false,
  ),
  Game(
    title: 'Aim',
    subtitle:
        '18 putts drawn randomly from your chosen distance range.\n1 putter',
    dbString: 'aim',
    short: 'aim',
    description: [
      'Choose a min and max distance. 18 putts are drawn randomly from that range - every round is different.',
      'Tap the basket to mark your hitpoint, then record the result.',
      'Hits score points equal to the distance index + 4 (4m = 4 pts, 15m = 15 pts).',
      'Misses cost points at short range: −6 at 4m, scaling to 0 at 10m and beyond. No penalty beyond 10m.',
      'Go long for higher scores - but the risk is yours.',
      'Accuracy = are you hitting the bullseye? It measures how close your average hitpoint is to where you aimed.',
      'Precision = are your shots landing together? It measures how tightly grouped your hitpoints are, even if they miss the target.',
    ],
    putters: '1',
    icon: Icons.gps_fixed,
    time: 2,
    game: const Aim(),
    free: false,
  ),
  Game(
    title: 'Putting Lab',
    subtitle: 'Test what makes you hit more.\nBattles and comparisons',
    dbString: 'puttinglab',
    short: 'lab',
    description: [
      'Test 2 to 10 putters, stances or anything else. Change only that one thing, and putt with all of them from the same distance.',
      'Battle: a set number of rounds. Putt once with every option each round. Tap the ones that missed, or the ones that went in, whichever is quicker.',
      'Most hits after the last round wins. If it is a tie, they share the title.',
      'Comparison: the app says what to putt with next. Keep going, over as many sessions as you like, until you are satisfied with the answer.',
      'A comparison shows the chance of each option being your best. More putts and fewer options make the answer more reliable.',
    ],
    putters: '10',
    icon: Icons.science,
    time: 3,
    game: const PuttingLabScreen(),
    free: true,
  ),
];
