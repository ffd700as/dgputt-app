import 'package:dgputt/components/center_loading.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/profile_data.dart';
import 'package:dgputt/providers/pdga_provider.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/screens/profile/components/putting_routine.dart';
import 'package:dgputt/screens/profile/views/account.dart';
import 'package:dgputt/screens/profile/views/badges.dart';
import 'package:dgputt/screens/profile/views/edit_profile.dart';
import 'package:dgputt/screens/profile/views/my_stats.dart';
import 'package:dgputt/screens/profile/views/settings.dart';
import 'package:dgputt/screens/progress/components/small_progress_card.dart';
import 'package:dgputt/services/time/time_service.dart';
import 'package:dgputt/utils/launch_url.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class Profile extends StatelessWidget {
  const Profile({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ProfileProvider>(
      builder: (context, value, _) {
        if (value.isLoading) {
          return const CenterLoading();
        } else {
          final isDark = Theme.of(context).brightness == Brightness.dark;

          final gradientColors = isDark
              ? [
                  const Color.fromARGB(255, 86, 73, 0),
                  const Color.fromARGB(255, 0, 44, 75),
                ]
              : [value.firstGradientColor, context.appColors.primary];

          return Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverAppBar(
                  backgroundColor: context.appColors.background,
                  // One more line with a favourite putter.
                  expandedHeight: value.favouritePutter == null ? 400 : 424,
                  pinned: true,
                  flexibleSpace: FlexibleSpaceBar(
                    background: AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      alignment: Alignment.center,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(16),
                        ),
                        gradient: LinearGradient(
                          colors: gradientColors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          profileTopArea(context, value),
                          const VerticalGap.medium(),
                          profileStats(context, value),
                          const VerticalGap.medium(),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverList(
                  delegate: SliverChildListDelegate([
                    PuttingRoutine(profileProvider: value),
                  ]),
                ),
              ],
            ),
          );
        }
      },
    );
  }

  SafeArea profileTopArea(BuildContext context, ProfileProvider value) {
    return SafeArea(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const Settings()),
                    );
                  },
                  icon: const Icon(Icons.settings),
                ),
                IconButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const Account()),
                    );
                  },
                  icon: const Icon(Icons.account_box),
                ),
                IconButton(
                  tooltip: 'Badges',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const Badges()),
                    );
                  },
                  icon: const Icon(Icons.workspace_premium),
                ),
                IconButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const EditProfile()),
                    );
                  },
                  icon: const Icon(Icons.mode_edit),
                ),
              ],
            ),
            playerInfo(context, value),
          ],
        ),
      ),
    );
  }

  Column playerInfo(BuildContext context, ProfileProvider value) {
    return Column(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: context.appColors.primary,
          child: Padding(
            padding: const EdgeInsets.all(2.0),
            child: Image.asset('assets/images/dgp_only_logo.png'),
          ),
        ),
        FittedBox(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26.0),
            child: AppText.heading1(value.displayName),
          ),
        ),
        RichText(
          text: TextSpan(
            text: 'dgputter since ',
            style: context.appText.bodySmall,
            children: [
              TextSpan(
                text: TimeService().returnMonthAndYear(value.memberSince),
                style: context.appText.bodySmall.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        if (value.country != null && value.country!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppText.bodySmall('Country: '),
                Text(
                  getCountryFlag(value.country!),
                  style: context.appText.bodySmall
                      .copyWith(fontWeight: FontWeight.bold)
                      .copyWith(
                        fontSize:
                            context.appText.bodySmall
                                .copyWith(fontWeight: FontWeight.bold)
                                .fontSize! *
                            2,
                      ),
                ),
                const HorizontalGap.small(),
                AppText.bodySmall(value.country!, fontWeight: FontWeight.bold),
              ],
            ),
          ),
        if (value.favouritePutter case final FavouritePutter putter)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.appDimensions.paddingPage.left,
            ),
            child: Text.rich(
              TextSpan(
                text: 'Favourite putter: ',
                children: [
                  TextSpan(
                    text: putter.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              style: context.appText.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        value.jylyRating != 0
            ? RichText(
                text: TextSpan(
                  text: 'JYLY Live Rating: ',
                  style: context.appText.bodySmall,
                  children: [
                    TextSpan(
                      text: value.jylyRating.toString(),
                      style: context.appText.bodySmall.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              )
            : Container(),
        Consumer<PdgaProvider>(
          builder: (context, value, _) {
            return value.pdgaNumber == ''
                ? Container()
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      InkWell(
                        onTap: () async => await openUrl(
                          'https://www.pdga.com/player/${value.pdgaNumber}',
                        ),
                        child: Text(
                          'PDGA #${value.pdgaNumber}',
                          style: context.appText.body
                              .copyWith(fontWeight: FontWeight.w600)
                              .copyWith(color: context.appColors.ctaPrimary),
                        ),
                      ),
                      const Icon(Icons.open_in_new, size: 15),
                    ],
                  );
          },
        ),
      ],
    );
  }

  Column profileStats(BuildContext context, ProfileProvider value) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: Row(
            children: [
              SmallProgressCard(
                color: context.appColors.surface,
                flex: 1,
                subtitle: 'putts'.toUpperCase(),
                data: NumberFormat(
                  "#,###",
                  "en_US",
                ).format(value.totalPutts).replaceAll(",", " ").toString(),
              ),
              SmallProgressCard(
                color: context.appColors.surface,
                flex: 1,
                subtitle: 'rounds'.toUpperCase(),
                data: NumberFormat(
                  "#,###",
                  "en_US",
                ).format(value.totalRounds).replaceAll(",", " ").toString(),
              ),
              SmallProgressCard(
                color: context.appColors.surface,
                flex: 1,
                subtitle: 'hits'.toUpperCase(),
                data: value.hitPercentage.isNaN
                    ? '-'
                    : '${value.hitPercentage.toStringAsFixed(1)}%',
              ),
            ],
          ),
        ),
        const VerticalGap.small(),
        AppButton.primary(
          label: 'All Putting Rounds',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyStats()),
            );
          },
          icon: Icons.bar_chart,
        ),
      ],
    );
  }
}
