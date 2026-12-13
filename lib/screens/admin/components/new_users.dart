import 'package:dgputt/providers/new_users_provider.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class NewUsers extends StatelessWidget {
  const NewUsers({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Consumer<NewUsersProvider>(
        builder: (context, provider, child) {
          var value = provider.lastWeeksNewUsers[0];
          final List<String> lastWeeksDates = value.keys.toList();
          final int todaysNewUsers = provider.todaysNewUsers.length;
          if (provider.isLoading) {
            return const ExpansionTile(
              leading: Icon(Icons.person_2),
              title: Text('Nye brukere'),
              trailing: CircularProgressIndicator.adaptive(),
            );
          } else {
            return ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ExpansionTile(
                textColor: context.appColors.textPrimary,
                iconColor: context.appColors.textPrimary,
                leading: Icon(
                  Icons.person_2,
                  color: context.appColors.textPrimary,
                ),
                title: AppText.body('Nye brukere', context: context),
                trailing: SizedBox(
                  width: 150,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        onPressed: () => provider.loadData(),
                        icon: const Icon(Icons.refresh),
                      ),
                      Text(
                        todaysNewUsers.toString(),
                        style: context.appText.body
                            .copyWith(fontWeight: FontWeight.bold)
                            .copyWith(
                              color: todaysNewUsers == 0
                                  ? context.appColors.error
                                  : context.appColors.success,
                            ),
                      ),
                    ],
                  ),
                ),
                expandedAlignment: Alignment.center,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ListHeader(text: 'Last 14 days'),
                  SizedBox(
                    height: 40,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      shrinkWrap: true,
                      itemCount: lastWeeksDates.length,
                      itemBuilder: (context, index) {
                        String date = lastWeeksDates[index];
                        int userCount = value[date]?.length ?? 0;
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: index.isEven
                                ? context.appColors.secondary.withValues(
                                    alpha: 0.05,
                                  )
                                : context.appColors.surface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              AppText.bodySmall(
                                '$userCount',
                                fontWeight: FontWeight.bold,
                              ), // Display the count of new users
                              AppText.label(date), // Display the date
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  ListHeader(
                    text:
                        'Today ${DateFormat('dd.MMM').format(DateTime.parse(DateTime.now().toString()))}',
                  ),
                  ListView.separated(
                    separatorBuilder: (context, index) => const Divider(),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: provider.todaysNewUsers.length,
                    itemBuilder: (context, index) {
                      final user = provider.todaysNewUsers[index];
                      // A Material rather than a decorated Container, so the
                      // tile's ink is not hidden by a coloured box.
                      return Material(
                        color: context.appColors.secondary.withValues(
                          alpha: 0.05,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText.bodySmall(
                                user['displayName'] ?? 'Unknown DisplayName',
                                fontWeight: FontWeight.bold,
                              ),
                              AppText.bodySmall(
                                user['email'] ?? 'Unknown Email',
                              ),
                            ],
                          ),
                          subtitle: AppText.bodySmall(
                            DateFormat(
                              'HH:mm',
                            ).format(DateTime.parse(user['created'])),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          }
        },
      ),
    );
  }
}
