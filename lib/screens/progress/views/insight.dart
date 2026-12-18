import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/screens/progress/components/last_five_rounds.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class GameData {
  GameData(this.game, this.putts);

  final String game;
  final double putts;
}

class Insight extends StatefulWidget {
  const Insight({super.key});

  @override
  InsightState createState() => InsightState();
}

class InsightState extends State<Insight> with AutomaticKeepAliveClientMixin {
  late DbService dbService;
  List<GameData> chartData = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    dbService = DbService();

    initChartData();
  }

  @override
  bool get wantKeepAlive => true;
  void initChartData() async {
    List<String> gameList = await dbService.fetchGameList();

    Map<String, double> gameDataMap = {};

    List<Future<Map<String, dynamic>>> databaseEventsFutures = gameList.map((
      game,
    ) async {
      DatabaseEvent databaseEvent = await dbService.fetchTotalGameData(game);
      return {'gameEvent': databaseEvent, 'game': game};
    }).toList();

    List<Map<String, dynamic>> databaseEvents = await Future.wait(
      databaseEventsFutures,
    );

    for (var event in databaseEvents) {
      DatabaseEvent databaseEvent = event['gameEvent'];
      String game = event['game'];

      if (databaseEvent.snapshot.value is Map) {
        Map<dynamic, dynamic> values =
            databaseEvent.snapshot.value as Map<dynamic, dynamic>;
        int firstDigitIndex = -1;
        for (int i = 0; i < game.length; i++) {
          final int code = game.codeUnitAt(i);
          if (code >= 48 && code <= 57) {
            firstDigitIndex = i;
            break;
          }
        }
        final String gameText = firstDigitIndex >= 0
            ? game.substring(0, firstDigitIndex)
            : game; // Remove trailing numbers and letters

        if (gameDataMap.containsKey(gameText)) {
          gameDataMap[gameText] =
              (gameDataMap[gameText] ?? 0) +
              double.parse(values['putts'].toString());
        } else {
          gameDataMap[gameText] = double.parse(values['putts'].toString());
        }
      }
    }

    setState(() {
      chartData = gameDataMap.entries
          .map((entry) => GameData(entry.key, entry.value))
          .toList();

      isLoading = false;
    });
  }

  List<dynamic> buildGameRounds(String game, Map<dynamic, dynamic>? allRounds) {
    Map data = allRounds ?? {};
    List<dynamic> rounds = [];
    if (game != '') {
      data.forEach((key, value) {
        if (value['game'].contains(game)) rounds.add(value);
      });
    } else {
      data.forEach((key, value) {
        rounds.add(value);
      });
    }
    rounds.sort(
      (a, b) =>
          DateTime.parse(b['dateTime'])
              .compareTo(DateTime.parse(a['dateTime'])),
    );

    return rounds;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final progressProvider = Provider.of<ProgressProvider>(context);
    final dst = settingsProvider.dst;
    final allRounds = progressProvider.allRounds;

    return Scaffold(
      body: ListView(
        children: [
          Card(
            elevation: 1,
            child: ExpansionTile(
              title: AppText.heading2('Played Games'),
              children: [
                SfCircularChart(
                  legend: const Legend(isVisible: true),
                  series: <CircularSeries>[
                    DoughnutSeries<GameData, String>(
                      dataSource: chartData,
                      pointColorMapper: (GameData data, _) =>
                          context.gameColors.colorForKey(data.game),
                      xValueMapper: (GameData data, _) => data.game,
                      yValueMapper: (GameData data, _) => data.putts,
                      dataLabelSettings: const DataLabelSettings(
                        isVisible: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          LastFiveRounds(rounds: buildGameRounds('', allRounds), dst: dst),
        ],
      ),
    );
  }
}
