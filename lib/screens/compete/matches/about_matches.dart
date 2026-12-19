import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/subscribe_button.dart';
import 'package:dgputt/screens/compete/matches/match_format_registry.dart';
import 'package:dgputt/screens/league/views/leagues/components/about_leagues.dart';
import 'package:material_ui/material_ui.dart';

class AboutMatches extends StatelessWidget {
  const AboutMatches({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => _showSheet(context),
      icon: const Icon(Icons.info_outline),
    );
  }

  void _showSheet(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'About Matches',
      height: 0.9,
      content: [
        const Column(
          children: [
            LeagueInfoTile(
              title: 'General',
              leading: Icons.info,
              text:
                  'Matches are head-to-head challenges between two players. '
                  'Send a challenge to any opponent, agree on the format, and play in real time. '
                  'Rated matches affect your rating; unrated matches are just for fun.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Challenging',
              leading: Icons.send,
              text:
                  'Tap a game format under "Create Match" to start a challenge. '
                  'Enter your opponent\'s display name and pick your settings (distance, rated/unrated). '
                  'Your challenge appears as pending until accepted. '
                  'You can only have one active or pending outgoing challenge at a time.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Accepting & Declining',
              leading: Icons.how_to_reg,
              text:
                  'Incoming challenges appear at the top of the Matches screen. '
                  'Tap Accept to start the match or Decline to reject it. '
                  'You can only accept one challenge at a time - if you already have an active match, '
                  'the Accept button is disabled until the current match finishes.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Playing',
              leading: Icons.play_circle,
              text:
                  'Once a challenge is accepted both players are taken into the match screen. '
                  'Submit your score after each set or round. '
                  'The match result is finalised when the required points or sets are reached. '
                  'An ongoing match can be cancelled by the challenger before any points are scored. To cancel an ongoing match, delete all scores, then cancel.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Game Formats',
              leading: Icons.sports_esports,
              text: MatchFormatRegistry.aboutGameFormatsText,
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Ratings',
              leading: Icons.bar_chart,
              text:
                  'Rated matches use an ELO-style system - winning against a stronger opponent earns more points, '
                  'losing to a weaker opponent costs more. '
                  'Rating changes are shown on the result card after each finished match. '
                  'Choose "Unrated" when setting up a challenge to play without affecting ratings.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Access',
              leading: Icons.lock_open,
              text:
                  'Creating a match requires a dgputt subscription, joining is free. '
                  'Tap any format tile to get started or upgrade.',
              showSubscriber: true,
              subscribeButton: Padding(
                padding: EdgeInsets.all(8),
                child: SubscribeButton(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
