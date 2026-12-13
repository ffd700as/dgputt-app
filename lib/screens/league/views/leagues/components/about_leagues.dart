import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/subscribe_button.dart';
import 'package:flutter/material.dart';

class AboutLeagues extends StatelessWidget {
  const AboutLeagues({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => showAboutLeagueSheet(context),
      icon: const Icon(Icons.info_outline),
    );
  }

  showAboutLeagueSheet(BuildContext context) {
    return bottomSheetScrollcontrolled(
      context: context,
      header: 'About dgputt League',
      height: 0.9,
      content: [
        const Column(
          children: [
            LeagueInfoTile(
              title: 'General',
              leading: Icons.info,
              text:
                  'dgputt League lets you run a season of events or a short series. Each event can have one or more rounds, and scores roll into overall league standings. Choose between classic leagues (players grouped and playing together on site) or virtual leagues (players can complete rounds anywhere during the event window).',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Join Event',
              leading: Icons.join_full,
              text:
                  'To sign up for an event you need to know the name of the league and the PIN.\nSelect the upcoming event and choose Join Event.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Playing',
              leading: Icons.play_circle,
              text:
                  'Wait for the event to start. Groups will be set up, and the app will tell you when it is ready to take your score. Select register scores for the round.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Leaderboards',
              leading: Icons.bar_chart,
              text:
                  'Scores shows each player’s rounds and putting stats; Standings sums event points across the season. By default, your 10 best rounds count toward standings (league admins can change the valid rounds setting).',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Game formats',
              leading: Icons.sports_esports,
              text:
                  'Stormputt: classic 36-putt or 18-putt format inside the circle.\nStations: play through defined stations with custom points per hit; great for skill challenges.\nCornhole: head-to-head matchplay,bracket or round-robin with per-set scoring and match results tracked across rounds.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Hosting a Putting League',
              leading: Icons.add,
              text:
                  'To host a putting league you need a dgputt subscription. You will then be able to create a league by clicking the plus in the bottom right corner.',
              showSubscriber: true,
              subscribeButton: Padding(
                padding: EdgeInsets.all(8.0),
                child: SubscribeButton(),
              ),
            ),
            LeagueInfoTile(
              title: 'Inspiration',
              leading: Icons.star,
              text:
                  'For inspiration, see the StormPutt 2022/23 League. This was a weekly league and includes 19 finished events from November 2022 through March 2023.',
              showSubscriber: false,
            ),
          ],
        ),
      ],
    );
  }
}

class LeagueInfoTile extends StatelessWidget {
  final String title;
  final IconData leading;
  final String text;
  final bool showSubscriber;
  final Widget? subscribeButton;
  const LeagueInfoTile({
    super.key,
    required this.title,
    required this.leading,
    required this.text,
    required this.showSubscriber,
    this.subscribeButton,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        leading: Icon(leading),
        title: Text(title),
        children: [
          Text(text),
          showSubscriber ? subscribeButton ?? Container() : Container(),
        ],
      ),
    );
  }
}
