import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/utils/launch_url.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Table displaying the global Jyly ratings.
class GlobalJylyTable extends StatelessWidget {
  final Map<String, dynamic>? jylyList;
  final Color color;
  final Map<String, Map<String, dynamic>> userProfiles;

  const GlobalJylyTable({
    super.key,
    required this.jylyList,
    required this.color,
    required this.userProfiles,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthYear = '(${DateFormat('MMM, yyyy').format(now)})';

    final currentUserUid = FirebaseAuth.instance.currentUser?.uid;
    final currentMap = jylyList?['current'];
    final entries = currentMap is Map
        ? currentMap.entries
              .map(
                (entry) => {
                  'uid': entry.key.toString(),
                  ...Map<String, dynamic>.from(entry.value as Map),
                },
              )
              .where(
                (e) =>
                    e['rounds'] != null &&
                    (e['rounds'] is num ? e['rounds'] >= 8 : false),
              )
              .toList()
        : (currentMap is List ? currentMap : []);

    entries.sort(
      (a, b) =>
          ((b['rating'] ?? 0) as num).compareTo((a['rating'] ?? 0) as num),
    );

    final currentRank =
        entries.indexWhere((e) => e['uid'] == currentUserUid) + 1;

    // Show a loading indicator if not all user profiles are available
    if (entries.any((e) => userProfiles[e['uid']] == null)) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    return Card(
      clipBehavior: Clip.hardEdge,
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            AppText.body(
              "Global Table $monthYear",
              fontWeight: FontWeight.bold,
            ),
            if (currentRank > 0)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: context.appColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: AppText.bodySmall(
                  '#$currentRank',
                  context: context,
                  fontWeight: FontWeight.bold,
                  color: context.appColors.onPrimary,
                ),
              ),
          ],
        ),
        childrenPadding: EdgeInsets.zero,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 16,
              dividerThickness: 1,
              headingRowColor: WidgetStateProperty.all(
                context.appColors.secondary,
              ),
              columns: [
                DataColumn(
                  label: Center(
                    child: AppText.bodySmall(
                      '#',
                      context: context,
                      fontWeight: FontWeight.bold,
                      color: context.appColors.onSecondary,
                    ),
                  ),
                  numeric: true,
                ),
                DataColumn(
                  label: AppText.bodySmall(
                    'User',
                    context: context,
                    fontWeight: FontWeight.bold,
                    color: context.appColors.onSecondary,
                  ),
                ),
                DataColumn(
                  label: AppText.bodySmall(
                    'Rating',
                    context: context,
                    fontWeight: FontWeight.bold,
                    color: context.appColors.onSecondary,
                  ),
                  numeric: true,
                ),
                DataColumn(
                  label: AppText.bodySmall(
                    'Rounds',
                    context: context,
                    fontWeight: FontWeight.bold,
                    color: context.appColors.onSecondary,
                  ),
                  numeric: true,
                ),
              ],
              rows: List.generate(entries.length, (idx) {
                final e = entries[idx] as Map<String, dynamic>;
                final uid = e['uid']?.toString() ?? '';
                final profile = userProfiles[uid] ?? {};
                final displayName = profile['displayName']?.toString() ?? '-';
                final pdgaNumber = profile['pdgaNumber']?.toString() ?? '';
                final isCurrentUser = uid == currentUserUid;
                final backgroundColor = isCurrentUser
                    ? context.appColors.primary
                    : (idx.isEven
                          ? context.appColors.surfaceMuted
                          : context.appColors.surface);
                final textColor = isCurrentUser
                    ? context.appColors.onPrimary
                    : null;

                return DataRow(
                  color: WidgetStateProperty.resolveWith<Color?>(
                    (states) => backgroundColor,
                  ),
                  cells: [
                    DataCell(
                      Center(
                        child: Text(
                          '${idx + 1}',
                          style: TextStyle(color: textColor),
                        ),
                      ),
                    ),
                    DataCell(
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: textColor),
                          ),
                          if (pdgaNumber.isNotEmpty)
                            InkWell(
                              onTap: () async => await openUrl(
                                'https://www.pdga.com/player/$pdgaNumber',
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(top: 2),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(50),
                                  gradient: const LinearGradient(
                                    colors: [kPdgaBlueC, kPdgaGreenC],
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppText.bodySmall(
                                      '#$pdgaNumber',
                                      fontWeight: FontWeight.bold,
                                      context: context,
                                      color: context.appColors.onSecondary,
                                    ),
                                    const HorizontalGap.tiny(),
                                    Icon(
                                      Icons.open_in_new,
                                      size: 12,
                                      color: context.appColors.onSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    DataCell(
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          e['rating']?.toString() ?? '-',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          e['rounds']?.toString() ?? '-',
                          style: TextStyle(color: textColor),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
