import 'package:dgputt/services/data/convert_services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class GlobalRounds extends StatelessWidget {
  const GlobalRounds({super.key, this.lastDaysRounds});

  final dynamic lastDaysRounds;

  @override
  Widget build(BuildContext context) {
    ConvertServices convert = ConvertServices();
    Map data = lastDaysRounds ?? {};
    List item = data.entries.map((e) => {'id': e.key, ...e.value}).toList();

    List sortedUtcRounds = item
        .where((e) => e.containsKey('dateTimeUtc'))
        .toList();

    sortedUtcRounds.sort((a, b) {
      DateTime aDate = DateTime.parse(a['dateTimeUtc']);
      DateTime bDate = DateTime.parse(b['dateTimeUtc']);
      return -aDate.compareTo(bDate);
    });
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppText.body('Antall rundar siste døgn: '),
            AppText.body(
              '${sortedUtcRounds.length}',
              fontWeight: FontWeight.bold,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            children: [
              SizedBox(
                width: context.appView.logicalWidth * 0.9,
                child: DataTable(
                  horizontalMargin: 8,
                  dividerThickness: 0.5,
                  showBottomBorder: true,
                  columnSpacing: 5,
                  // heading styles
                  headingRowHeight: 0,

                  dataTextStyle: context.appText.bodySmall,
                  columns: const [
                    DataColumn(label: Text('')),
                    DataColumn(label: Text('')),
                    DataColumn(label: Text('')),
                    DataColumn(label: Text('')),
                    DataColumn(label: Text('')),
                    DataColumn(label: Text('')),
                  ],
                  rows: List<DataRow>.generate(sortedUtcRounds.length, (index) {
                    var data = sortedUtcRounds[index];
                    return DataRow(
                      cells: [
                        DataCell(AppText.label((index + 1).toString())),
                        DataCell(
                          AppText.label(
                            '${DateFormat('dd.MMM\nHH:mm').format(DateTime.parse(data['dateTimeUtc']))} UTC',
                          ),
                        ),
                        DataCell(
                          FutureBuilder<String>(
                            future: convert.getDisplayNameFromUid(data['user']),
                            builder: (context, snapshot) {
                              if (snapshot.hasData) {
                                return Text(snapshot.data!);
                              }
                              return AppText.body(
                                '             ',
                                context: context,
                              );
                            },
                          ),
                        ),
                        DataCell(
                          Text(
                            convert.convertDbGameString(data['game']),
                            style: context.appText.bodySmall
                                .copyWith(fontWeight: FontWeight.bold)
                                .copyWith(
                                  color: context.gameColors.colorForKey(
                                    data['game'],
                                  ),
                                ),
                          ),
                        ),
                        DataCell(
                          AppText.label(
                            convert.convertDstIndexToMeterFeet(data['game']),
                          ),
                        ),
                        DataCell(
                          AppText.bodySmall(
                            data['game'].contains('hundred') ||
                                    data['game'].contains('runsjo')
                                ? data['putts'].toString()
                                : data['score'].toString(),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
