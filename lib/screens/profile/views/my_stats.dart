import 'dart:async';
import 'dart:math';

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/screens/progress/components/small_progress_card.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/utils/custom_game_round.dart';
import 'package:dgputt/utils/own_game_stats.dart';
import 'package:dgputt/utils/stations_round_label.dart';
import 'package:provider/provider.dart';

class MyStats extends StatefulWidget {
  const MyStats({super.key, this.rounds});

  /// The player's stored rounds; the signed-in player's own by default.
  final DatabaseReference? rounds;

  @override
  State<MyStats> createState() => _RoundsState();
}

class _RoundsState extends State<MyStats> {
  late final DatabaseReference dbPersonalRef =
      widget.rounds ??
      FirebaseDatabase.instance.ref(
        '_dgputt2/${FirebaseAuth.instance.currentUser!.uid}',
      );

  String? chosenFilter = 'all';

  final List<String> gameData = const [
    'all',
    'stormputt',
    'twenty',
    'fifty',
    'jyly',
    'froysa',
    'hundred',
    'shuffle',
    'aim',
    'madslien',
    'runsjo',
    'survival',
    'jylylong',
    'cornhole',
    'sevens',
    'streak',
    'stations',
    'puttinglab',
  ];

  /// Start of the filter values for the player's own games; the id follows.
  static const String _ownGame = 'own:';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (mounted && uid != null) context.read<CustomGamesProvider>().load(uid);
    });
  }

  bool _matchesFilter(Map round, String filter) {
    final own = customGameOfRound(round, const []);
    if (filter.startsWith(_ownGame)) return '$_ownGame${own?.id}' == filter;
    if (own != null) return false;
    return round['game'].contains(filter) ||
        (filter == 'cornhole' && round['game'].contains('charlotte'));
  }

  String _filterName(String filter, List<CustomGame> ownGames) {
    for (final game in ownGames) {
      if (filter == '$_ownGame${game.id}') return game.name;
    }
    return ConvertServices().convertDbGameString(filter);
  }

  /// Results of the own game in [filter] with the rules it has now, or null
  /// when another game is chosen.
  OwnGameStats? _ownStats(
    String? filter,
    List<CustomGame> ownGames,
    List<dynamic> rounds,
  ) {
    for (final game in ownGames) {
      if (filter == '$_ownGame${game.id}') {
        return OwnGameStats.of(
          StationVariant.gameKeyFor(game.config),
          rounds.cast<Map<Object?, Object?>>(),
        );
      }
    }
    return null;
  }

  bool isDeleting = false;
  bool deleteSuccess = false;
  String deletingRoundId = '';

  Future<void> onDeleteConfirmed(String roundId) async {
    setState(() {
      isDeleting = true;
      deleteSuccess = false;
      deletingRoundId = roundId;
    });

    final roundRef = FirebaseDatabase.instance.ref(
      '_dgputt2/${FirebaseAuth.instance.currentUser!.uid}/$roundId',
    );

    try {
      // triggers the cloud function
      await roundRef.update({'isDeleted': true});

      final deleted = await roundRef.onValue
          .firstWhere((event) => !event.snapshot.exists)
          .timeout(
            const Duration(seconds: 20),
            onTimeout: () {
              throw TimeoutException(
                'The round delete did not finish in time.',
              );
            },
          );

      if (!deleted.snapshot.exists && mounted) {
        setState(() {
          deleteSuccess = true;
        });
        await Future.delayed(const Duration(milliseconds: 2500));
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackbar('Delete failed', e.toString(), context);
      }
    } finally {
      if (mounted) {
        setState(() {
          isDeleting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ConvertServices convert = ConvertServices();
    final ownGames = context.watch<CustomGamesProvider>().games;
    return isDeleting
        ? Scaffold(
            appBar: AppBar(
              title: AppText.heading1('Putting Rounds', context: context),
              leading: Container(),
            ),
            body: isDeleting && deleteSuccess == false
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 200,
                          child: CupertinoActivityIndicator(
                            radius: 70,
                            color: context.appColors.error,
                            animating: true,
                          ),
                        ),
                        AppText.body(
                          'Deleting round and updating stats...',
                          fontWeight: FontWeight.bold,
                        ),
                      ],
                    ),
                  )
                : (isDeleting && deleteSuccess == true)
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 200,
                          child: Lottie.asset(
                            'assets/lottie/LottieCheck.json',
                            height: 200,
                            width: 200,
                            repeat: false,
                            fit: BoxFit.cover,
                          ),
                        ),
                        AppText.body(
                          'Round deleted and stats updated!',
                          fontWeight: FontWeight.bold,
                        ),
                      ],
                    ),
                  )
                : Container(),
          )
        : Scaffold(
            appBar: AppBar(
              title: AppText.heading2('Putting Rounds', context: context),
              actions: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Center(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        icon: const Icon(Icons.filter_alt),
                        alignment: Alignment.center,
                        borderRadius: BorderRadius.circular(8),
                        value: chosenFilter,
                        onChanged: (String? value) {
                          setState(() {
                            chosenFilter = value;
                          });
                        },
                        items:
                            [
                              ...gameData,
                              for (final game in ownGames)
                                '$_ownGame${game.id}',
                            ].map<DropdownMenuItem<String>>((String value) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 140,
                                    ),
                                    child: Text(
                                      _filterName(value, ownGames),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: StreamBuilder(
              stream: dbPersonalRef.onValue,
              builder: (BuildContext context, AsyncSnapshot snapshot) {
                if (snapshot.hasData) {
                  Map? data = snapshot.data.snapshot.value;
                  List item = [];
                  if (data == null) {
                    return const Center(child: Text('No putting?'));
                  }
                  if (chosenFilter != 'all') {
                    if (data.values.any(
                          (element) => _matchesFilter(element, chosenFilter!),
                        ) ==
                        false) {
                      return Center(
                        child: Text(
                          'No ${_filterName(chosenFilter!, ownGames)} rounds...',
                        ),
                      );
                    }
                    data.forEach((index, data) {
                      if (_matchesFilter(data, chosenFilter!)) {
                        item.add({'user': index, ...data});
                      }
                    });
                  } else {
                    data.forEach(
                      (index, data) => item.add({'user': index, ...data}),
                    );
                  }

                  // sorts the list from most to fewest rounds
                  List sortedRounds = List.of(item);
                  sortedRounds.sort((a, b) {
                    return -a['dateTime'].compareTo(b['dateTime']);
                  });
                  var totalPutts = sortedRounds
                      .map((e) => e['putts'])
                      .fold(0, (dynamic a, b) => a + b);
                  var totalRounds = sortedRounds.length;
                  var totalHits = sortedRounds
                      .map((e) => e['hits'])
                      .fold(0, (dynamic a, b) => a + b);
                  final own = _ownStats(chosenFilter, ownGames, sortedRounds);
                  var pb = sortedRounds
                      .map((e) => e['score'] as int? ?? 0)
                      .reduce(max);

                  var totalScore = sortedRounds
                      .map((e) => e['score'])
                      .fold(0, (dynamic a, b) => a + b);

                  var perfectRounds = sortedRounds.where((e) {
                    return (e['hits'] / e['putts'] == 1);
                  }).length;

                  return Column(
                    children: [
                      Row(
                        children: [
                          SmallProgressCard(
                            color: context.appColors.surface,
                            flex: 1,
                            subtitle: 'putts'.toUpperCase(),
                            data: totalPutts.toString(),
                          ),
                          SmallProgressCard(
                            color: context.appColors.surface,
                            flex: 1,
                            subtitle: 'rounds'.toUpperCase(),
                            data: totalRounds.toString(),
                          ),
                          SmallProgressCard(
                            color: context.appColors.surface,
                            flex: 1,
                            subtitle: 'hits'.toUpperCase(),
                            data:
                                ((totalHits / totalPutts) * 100)
                                    .toStringAsFixed(1) +
                                '%',
                          ),
                        ],
                      ),
                      chosenFilter != 'all'
                          ? Row(
                              children: [
                                chosenFilter == 'stormputt' ||
                                        chosenFilter == 'jyly' ||
                                        chosenFilter!.startsWith(_ownGame)
                                    ? SmallProgressCard(
                                        color: context.appColors.surface,
                                        flex: 1,
                                        subtitle: 'pb'.toUpperCase(),
                                        data: own?.bestText ?? pb.toString(),
                                      )
                                    : Container(),
                                SmallProgressCard(
                                  color: context.appColors.surface,
                                  flex: 1,
                                  subtitle: 'perfect rounds'.toUpperCase(),
                                  data: perfectRounds.toString(),
                                ),
                                SmallProgressCard(
                                  color: context.appColors.surface,
                                  flex: 1,
                                  subtitle: 'avg score'.toUpperCase(),
                                  data: own != null
                                      ? own.averageText
                                      : chosenFilter == 'stormputt'
                                      ? ((totalHits / totalPutts) * 36)
                                            .toStringAsFixed(1)
                                      : chosenFilter == 'twenty'
                                      ? ((totalHits / totalPutts) * 20)
                                            .toStringAsFixed(1)
                                      : chosenFilter == 'fifty'
                                      ? ((totalHits / totalPutts) * 50)
                                            .toStringAsFixed(1)
                                      : chosenFilter == 'jyly'
                                      ? (totalScore / totalRounds)
                                            .toStringAsFixed(0)
                                      : chosenFilter == 'hundred'
                                      ? (totalPutts / totalRounds)
                                            .toStringAsFixed(1)
                                      : chosenFilter == 'runsjo'
                                      ? (totalPutts / totalRounds)
                                            .toStringAsFixed(0)
                                      : chosenFilter == 'survival'
                                      ? (totalScore / totalRounds)
                                            .toStringAsFixed(0)
                                      : chosenFilter == 'madslien'
                                      ? (totalScore / totalRounds)
                                            .toStringAsFixed(0)
                                      : '-',
                                ),
                              ],
                            )
                          : Container(),
                      Expanded(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: item.length,
                          itemBuilder: (context, index) {
                            final stations = stationsRoundLabel(
                              sortedRounds[index],
                            );
                            final own = customGameOfRound(
                              sortedRounds[index],
                              ownGames,
                            );
                            final notes = [
                              if (own == null &&
                                  stations != null &&
                                  stations.format.isNotEmpty)
                                stations.format,
                              if (!countsInTotals(sortedRounds[index]))
                                'Not in totals',
                              ...?sortedRounds[index]['tags'],
                            ];
                            return Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 0,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color:
                                      sortedRounds[index]['tags'] != null &&
                                          sortedRounds[index]['tags'].contains(
                                            'Incomplete',
                                          )
                                      ? context.appColors.error
                                      : context.appColors.background,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              width: double.infinity,
                              height: 80,
                              child: Dismissible(
                                key: UniqueKey(),
                                dismissThresholds: const {
                                  DismissDirection.endToStart: 0.2,
                                },
                                onDismissed: (direction) =>
                                    HapticFeedback.vibrate(),
                                movementDuration: const Duration(
                                  milliseconds: 300,
                                ),
                                confirmDismiss: (direction) async {
                                  final bool shouldDelete = await showDialog(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: AppText.body(
                                        'Delete round?',
                                        context: context,
                                      ),
                                      content: AppText.body(
                                        'This cannot be undone.',
                                        context: context,
                                      ),
                                      actions: [
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            backgroundColor:
                                                context.appColors.error,
                                          ),
                                          onPressed: () =>
                                              Navigator.of(context).pop(true),
                                          child: AppText.body(
                                            'Delete',
                                            fontWeight: FontWeight.bold,
                                            color:
                                                context.appColors.onSecondary,
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(context).pop(false),
                                          child: AppText.body(
                                            'Cancel',
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (shouldDelete) {
                                    onDeleteConfirmed(
                                      sortedRounds[index]['user'],
                                    );
                                  }
                                  return shouldDelete;
                                },
                                background: Container(
                                  color: context.appColors.error,
                                  child: Icon(
                                    Icons.delete,
                                    color: context.appColors.surface,
                                  ),
                                ),
                                child: Card(
                                  elevation: 0,
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 8.0),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 10,
                                              decoration: BoxDecoration(
                                                color:
                                                    own?.color.of(context) ??
                                                    context.gameColors.colorForKey(
                                                      sortedRounds[index]['game'],
                                                    ),
                                                borderRadius:
                                                    const BorderRadius.only(
                                                      topLeft: Radius.circular(
                                                        3,
                                                      ),
                                                      bottomLeft:
                                                          Radius.circular(3),
                                                    ),
                                              ),
                                            ),
                                            const HorizontalGap.small(),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Row(
                                                  children: [
                                                    if (own != null) ...[
                                                      Icon(
                                                        own.icon.data,
                                                        color: own.color.of(
                                                          context,
                                                        ),
                                                        size: 18,
                                                      ),
                                                      const HorizontalGap.tiny(),
                                                    ],
                                                    if (own != null)
                                                      // As wide as the line under it.
                                                      ConstrainedBox(
                                                        constraints:
                                                            const BoxConstraints(
                                                              maxWidth: 156,
                                                            ),
                                                        child: AppText.body(
                                                          own.name,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      )
                                                    else ...[
                                                      AppText.body(
                                                        convert.convertDbGameString(
                                                          sortedRounds[index]['game'],
                                                        ),
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),

                                                      AppText.bodySmall(
                                                        convert.convertDstIndexToMeterFeet(
                                                          sortedRounds[index]['game'],
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                AppText.label(
                                                  DateFormat(
                                                    'dd.MM.yyyy hh:mm a',
                                                  ).format(
                                                    DateTime.parse(
                                                      sortedRounds[index]['dateTime'],
                                                    ),
                                                  ),
                                                ),
                                                if (stations != null &&
                                                    notes.isNotEmpty)
                                                  SizedBox(
                                                    width: 180,
                                                    child: AppText.label(
                                                      notes.join(' · '),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  )
                                                else if (stations == null &&
                                                    sortedRounds[index]['tags'] !=
                                                        null)
                                                  AppText.label(
                                                    '${sortedRounds[index]['tags'].reduce((value, element) => '$value, $element')}',
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        SizedBox(
                                          width: 100, // SizeConfig.screenWidth * 0.25,
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Column(
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Text(
                                                            sortedRounds[index]['game']
                                                                        .contains(
                                                                          'hundred',
                                                                        ) ||
                                                                    sortedRounds[index]['game']
                                                                        .contains(
                                                                          'runsjo',
                                                                        ) ||
                                                                    sortedRounds[index]['game']
                                                                        .contains(
                                                                          'madslien',
                                                                        )
                                                                ? sortedRounds[index]['putts']
                                                                      .toString()
                                                                : stations?.value ??
                                                                      sortedRounds[index]['score']
                                                                          .toString(),
                                                            style:
                                                                sortedRounds[index]['hits'] /
                                                                        sortedRounds[index]['putts'] ==
                                                                    1
                                                                ? context
                                                                      .appText
                                                                      .body
                                                                      .copyWith(
                                                                        fontWeight:
                                                                            FontWeight.bold,
                                                                      )
                                                                : context
                                                                      .appText
                                                                      .body,
                                                          ),
                                                          sortedRounds[index]['hits'] /
                                                                      sortedRounds[index]['putts'] ==
                                                                  1
                                                              ? Icon(
                                                                  Icons.star,
                                                                  color: context
                                                                      .appColors
                                                                      .primary,
                                                                  size: 12,
                                                                )
                                                              : Container(),
                                                        ],
                                                      ),
                                                      AppText.label(
                                                        (stations?.label ??
                                                                'score')
                                                            .toUpperCase(),
                                                      ),
                                                    ],
                                                  ),
                                                  Column(
                                                    children: [
                                                      AppText.body(
                                                        ((sortedRounds[index]['hits'] /
                                                                        sortedRounds[index]['putts']) *
                                                                    100)
                                                                .toStringAsFixed(
                                                                  0,
                                                                ) +
                                                            '%',
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                      AppText.label(
                                                        'hits'.toUpperCase(),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                  // ],
                  // );
                }
                return SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.8,
                  child: const Center(child: Text('Loading...')),
                );
              },
            ),
          );
  }
}

class RoundsDataCard extends StatelessWidget {
  final String? game;
  final String? gameShort;
  final String? data;
  final Color? color;
  final Function? press;

  const RoundsDataCard({
    super.key,
    this.data,
    this.color,
    this.gameShort,
    this.game,
    this.press,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: InkWell(
        onTap: press as void Function()?,
        child: Container(
          padding: const EdgeInsets.all(4),
          width: 50,
          decoration: BoxDecoration(
            color: context.appColors.surface,
            border: Border(bottom: BorderSide(width: 2, color: color!)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppText.body(data!, fontWeight: FontWeight.bold),
              AppText.label(gameShort!.toUpperCase()),
            ],
          ),
        ),
      ),
    );
  }
}
