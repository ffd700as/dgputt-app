import 'package:dgputt/utils/stations_round_label.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class LastFiveRounds extends StatelessWidget {
  final List rounds;
  final List<String?> dst;

  const LastFiveRounds({super.key, required this.rounds, required this.dst});

  @override
  Widget build(BuildContext context) {
    final ConvertServices convert = ConvertServices();
    return Card(
      child: ExpansionTile(
        title: AppText.heading2('Latest Rounds'),
        children: [
          SizedBox(
            height: 300,
            child: ListView.builder(
              itemCount: rounds.length >= 10 ? 10 : rounds.length,
              shrinkWrap: true,
              itemBuilder: (context, index) {
                bool froysa = rounds[index]['game'].contains('froysa');
                final stations = stationsRoundLabel(rounds[index]);
                return Card(
                  elevation: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: context.gameColors
                            .colorForKey(rounds[index]['game'])
                            .withValues(alpha: 0.2),
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      AppText.body(
                                        convert.convertDbGameString(
                                          rounds[index]['game'],
                                        ),
                                        fontWeight: FontWeight.bold,
                                      ),
                                      AppText.bodySmall(
                                        convert.convertDstIndexToMeterFeet(
                                          rounds[index]['game'],
                                        ),
                                      ),
                                    ],
                                  ),
                                  AppText.label(
                                    DateFormat('dd.MM.yyyy hh:mm a').format(
                                      DateTime.parse(rounds[index]['dateTime']),
                                    ),
                                  ),
                                  if (stations != null)
                                    SizedBox(
                                      width: 200,
                                      child: AppText.label(
                                        [
                                          if (stations.format.isNotEmpty)
                                            stations.format,
                                          ...?rounds[index]['tags'],
                                        ].join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    )
                                  else if (rounds[index]['tags'] != null)
                                    AppText.label(
                                      '${rounds[index]['tags'].reduce((value, element) => '$value, $element')}',
                                    ),
                                ],
                              ),
                              SizedBox(
                                width: 100,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              rounds[index]['game'].contains(
                                                        'hundred',
                                                      ) ||
                                                      rounds[index]['game']
                                                          .contains('runsjo')
                                                  ? rounds[index]['putts']
                                                        .toString()
                                                  : stations?.value ??
                                                        rounds[index]['score']
                                                            .toString(),
                                              style:
                                                  rounds[index]['hits'] /
                                                          rounds[index]['putts'] ==
                                                      1
                                                  ? context.appText.body
                                                        .copyWith(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        )
                                                  : context.appText.body,
                                            ),
                                            rounds[index]['hits'] /
                                                        rounds[index]['putts'] ==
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
                                          (stations?.label ?? 'score')
                                              .toUpperCase(),
                                        ),
                                      ],
                                    ),
                                    Column(
                                      children: [
                                        AppText.body(
                                          ((rounds[index]['hits'] /
                                                          rounds[index]['putts']) *
                                                      100)
                                                  .toStringAsFixed(0) +
                                              '%',
                                          fontWeight: FontWeight.bold,
                                        ),
                                        AppText.label('hits'.toUpperCase()),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          rounds[index]['game'].contains('jyly') ||
                                  rounds[index]['game'].contains('stormputt') ||
                                  froysa
                              ? SizedBox(
                                  height: 60,
                                  child: ListView.builder(
                                    itemCount: froysa ? 4 : 6,
                                    shrinkWrap: true,
                                    scrollDirection: Axis.horizontal,
                                    itemBuilder: (context, i) {
                                      int ix;
                                      if (froysa) {
                                        ix = i == 2
                                            ? 3
                                            : i == 3
                                            ? 4
                                            : i;
                                      } else if (rounds[index]['game'].contains(
                                        'jylylong',
                                      )) {
                                        // For jylylong, shift indexes by +6
                                        ix = i + 6;
                                      } else {
                                        ix = i + 1;
                                      }
                                      return Column(
                                        children: [
                                          AppText.bodySmall(dst[ix]!),
                                          Container(
                                            alignment: Alignment.center,
                                            padding: const EdgeInsets.all(4),
                                            margin: const EdgeInsets.only(
                                              right: 4,
                                            ),
                                            color: context.gameColors
                                                .colorForKey(
                                                  rounds[index]['game'],
                                                ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                AppText.bodySmall(
                                                  '${rounds[index]['hitsPerDst'][ix]}/${rounds[index]['puttsPerDst'][ix]}',
                                                  fontWeight: FontWeight.bold,
                                                  color: context
                                                      .appColors
                                                      .onSecondary,
                                                ),
                                                AppText.label(
                                                  rounds[index]['puttsPerDst'][ix] ==
                                                          0
                                                      ? '-'
                                                      : ((rounds[index]['hitsPerDst'][ix] /
                                                                        rounds[index]['puttsPerDst'][ix]) *
                                                                    100)
                                                                .toStringAsFixed(
                                                                  0,
                                                                ) +
                                                            '%',
                                                  textAlign: TextAlign.center,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  color: context
                                                      .appColors
                                                      .onSecondary,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                )
                              : Container(),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
