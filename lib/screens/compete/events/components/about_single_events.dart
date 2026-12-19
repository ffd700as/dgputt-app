import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/subscribe_button.dart';
import 'package:dgputt/screens/league/views/leagues/components/about_leagues.dart';
import 'package:material_ui/material_ui.dart';

class AboutSingleEvents extends StatelessWidget {
  const AboutSingleEvents({super.key});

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
      header: 'About Single Events',
      height: 0.9,
      content: [
        const Column(
          children: [
            LeagueInfoTile(
              title: 'General',
              leading: Icons.info,
              text:
                  'Single Events are standalone competitions - no season or league needed. '
                  'Anyone with the event name can find and join. Scores are tracked in real time '
                  'and a leaderboard is shown during and after the event.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Finding & Joining',
              leading: Icons.search,
              text:
                  'Tap "Find Event" and search by event name. '
                  'Select the event from the list and tap Join Event. '
                  'Single events are open - no PIN required.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Nearby Events',
              leading: Icons.location_on,
              text:
                  'The Find Event screen can sort events by distance from your current location. '
                  'Tap the location icon in the top right to enable this. '
                  'Events without coordinates are listed after nearby ones, sorted by date. '
                  'Online events are shown separately and are not affected by location.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Playing',
              leading: Icons.play_circle,
              text:
                  'Wait for the host to start the event. '
                  'Once started, groups are set up and you will be prompted to register your score. '
                  'Flex events let you play and submit at any time within the event window.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Check-in',
              leading: Icons.how_to_reg,
              text:
                  'Events with check-in enabled require you to confirm your arrival before the host starts. '
                  'Tap "Check In" on the event screen when you arrive at the venue.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Game formats',
              leading: Icons.sports_esports,
              text:
                  'StormPutt: 18 or 36 putts from inside the circle - classic putting format.\n'
                  'Stations: play through defined stations with custom points per hit.\n'
                  'Cornhole: head-to-head matchplay with per-set scoring.\n'
                  'Flex: players complete their round anytime during the event window.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Player Limit',
              leading: Icons.group,
              text:
                  'Hosts can cap the number of participants. '
                  'Once the limit is reached, registration closes. '
                  'No limit means anyone can join until the event starts.',
              showSubscriber: false,
            ),
            LeagueInfoTile(
              title: 'Hosting a Single Event',
              leading: Icons.add,
              text:
                  'Creating and hosting single events requires a dgputt subscription. '
                  'Tap the + button on the Single Events screen to get started.',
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
