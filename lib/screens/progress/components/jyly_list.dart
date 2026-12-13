import 'package:dgputt/services/data/convert_services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class JylyList extends StatelessWidget {
  final dynamic jylyList;
  final List sortedList;

  JylyList({super.key, this.jylyList})
    : sortedList = _sortedJylyRatings(jylyList);

  static List _sortedJylyRatings(dynamic data) {
    List list = [];
    Map map = data['current'];
    map.removeWhere((key, value) => value['rounds'] < 8);
    map.forEach((index, data) {
      list.add({
        'user': index,
        'rating': data['rating'],
        'rounds': data['rounds'],
      });
    });

    list.sort((a, b) => (b['rating']).compareTo(a['rating']));

    return list;
  }

  static int _usersPosition(List list) {
    int userIndex =
        list.indexWhere(
          (e) => e['user'] == FirebaseAuth.instance.currentUser?.uid,
        ) +
        1;

    return userIndex;
  }

  static String _suffix(int index) {
    int lastDigit = index % 10;
    if ((index % 100 - lastDigit) == 10) {
      // 11, 12, 13 ...
      return 'th';
    }

    switch (lastDigit) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  @override
  Widget build(BuildContext context) {
    List list = _sortedJylyRatings(jylyList);
    int userIndex = _usersPosition(list);
    final ExpansibleController controller = ExpansibleController();

    return Card(
      child: ExpansionTile(
        backgroundColor: context.gameColors.jyly,
        collapsedBackgroundColor: context.gameColors.jyly,
        iconColor: context.appColors.surface,
        collapsedIconColor: context.appColors.surface,
        controller: controller,
        title: AppText.heading2(
          'Global Table',
          color: context.appColors.onSecondary,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.bodySmall(
              DateFormat(
                'MMM, yyyy',
              ).format(DateTime(DateTime.now().year, DateTime.now().month)),
              color: context.appColors.onSecondary,
            ),
            Row(
              children: [
                AppText.bodySmall(
                  'Your position: ',
                  color: context.appColors.onSecondary,
                ),
                AppText.bodySmall(
                  userIndex.toString() + _suffix(userIndex),
                  fontWeight: FontWeight.bold,
                  color: context.appColors.onSecondary,
                ),
              ],
            ),
            AppText.bodySmall(
              'Updates the 1st of every month\n8 rounds required',
              color: context.appColors.onSecondary,
            ),
          ],
        ),
        children: [
          DataTable(
            columnSpacing: context.appView.logicalWidth * 0.05,
            headingRowHeight: 20,
            headingTextStyle: context.appText.bodySmall.copyWith(
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
            headingRowColor: WidgetStateProperty.resolveWith(
              (_) => context.appColors.secondary,
            ),
            dataTextStyle: context.appText.bodySmall,
            columns: const [
              DataColumn(label: Text('')),
              DataColumn(label: Text('User')),
              DataColumn(label: Text('Rating')),
              DataColumn(label: Text('Rounds')),
            ],
            rows: List<DataRow>.generate(list.length, (index) {
              return DataRow(
                color:
                    list[index]['user'] ==
                        FirebaseAuth.instance.currentUser!.uid
                    ? WidgetStatePropertyAll(context.appColors.primary)
                    : null,
                cells: [
                  DataCell(Text((index + 1).toString())),
                  DataCell(
                    FutureBuilder(
                      future: ConvertServices().getDisplayNameFromUid(
                        list[index]['user'],
                      ),
                      builder: (BuildContext context, AsyncSnapshot snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return Container();
                        }
                        return Text(snapshot.data);
                      },
                    ),
                  ),
                  DataCell(
                    AppText.bodySmall(
                      '${list[index]['rating']}',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  DataCell(Text('${list[index]['rounds']}')),
                ],
              );
            }),
          ),
          TextButton(
            onPressed: () {
              controller.collapse();
            },
            child: Text(
              'Close',
              style: context.appText.body
                  .copyWith(fontWeight: FontWeight.bold)
                  .copyWith(color: context.appColors.secondary),
            ),
          ),
        ],
      ),
    );
  }
}
