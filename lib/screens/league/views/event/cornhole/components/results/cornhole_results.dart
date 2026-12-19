import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/results/match_card.dart';
import 'package:dgputt/services/league/cornhole_match_queue_service.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class CornholeResults extends StatelessWidget {
  final int roundIndex;

  const CornholeResults({super.key, required this.roundIndex});

  String _pairLabelForUid(LeagueEventProvider v, String? uid, String fallback) {
    if (uid == null || uid.isEmpty || uid == 'BYE') return fallback;
    final match = v.players.where((p) => p.uid == uid);
    if (match.isEmpty) return fallback;
    return v.pairLabelForPlayer(match.first);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, child) {
        if (value.activeEvent == null) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }

        final List<CornholeMatch>? matches = value.matchesPerRound[roundIndex];

        if (matches == null || matches.isEmpty) {
          return const Center(child: Text('No matches for this round.'));
        }

        // The queue puts these in playing order; this list only needs the
        // team labels resolved first.
        final List<CornholeMatch> sortedMatches = List<CornholeMatch>.from(
          matches,
        );

        if (value.isDoubles) {
          for (final m in sortedMatches) {
            final String p1Uid = m.player1['uid']?.toString() ?? '';
            final String p2Uid = m.player2['uid']?.toString() ?? '';
            final String p1Name = m.player1['displayName']?.toString() ?? '';
            final String p2Name = m.player2['displayName']?.toString() ?? '';
            final List<LeaguePlayer> p1Members = [];
            final List<LeaguePlayer> p2Members = [];
            if (m.player1['members'] is List) {
              for (final member in m.player1['members']) {
                if (member is Map && member['uid'] != null) {
                  p1Members.add(
                    LeaguePlayer(
                      uid: member['uid']?.toString(),
                      displayName: member['displayName']?.toString(),
                    ),
                  );
                }
              }
            }
            if (m.player2['members'] is List) {
              for (final member in m.player2['members']) {
                if (member is Map && member['uid'] != null) {
                  p2Members.add(
                    LeaguePlayer(
                      uid: member['uid']?.toString(),
                      displayName: member['displayName']?.toString(),
                    ),
                  );
                }
              }
            }
            m.player1['displayName'] = p1Members.isNotEmpty
                ? value.teamLabelForMembers(p1Members, pairId: p1Uid)
                : _pairLabelForUid(value, p1Uid, p1Name);
            m.player2['displayName'] = p2Members.isNotEmpty
                ? value.teamLabelForMembers(p2Members, pairId: p2Uid)
                : _pairLabelForUid(value, p2Uid, p2Name);
          }
        }

        final CornholeMatchQueue queue = CornholeMatchQueueService.build(
          sortedMatches,
          baskets: value.activeEvent?.baskets,
        );

        final String? currentUserUid = value.uid;
        final bool isEntrant =
            currentUserUid != null &&
            value.players.any((player) => player.uid == currentUserUid);
        final CornholeMyMatch? mine = isEntrant
            ? CornholeMatchQueueService.findMine(sortedMatches, currentUserUid)
            : null;

        final List<Widget> children = [];

        // Once the viewer's match is finished its card goes on top; until
        // then a short line says which match is theirs and against whom.
        final CornholeMatch? lifted =
            mine != null && CornholeMatchQueueService.liftToTop(mine, queue)
            ? mine.match
            : null;
        if (lifted != null) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: MatchCard(match: lifted, initiallyExpanded: false),
            ),
          );
        } else if (mine != null) {
          children.add(
            _MyMatchLine(text: CornholeMatchQueueService.describe(mine, queue)),
          );
        }

        void addHeader(String text) {
          children.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: AppText.body(text, fontWeight: FontWeight.bold),
            ),
          );
        }

        // Playing now at the top, then what starts next, then what waits
        // for a basket, and finished matches at the bottom.
        void addSection(String title, List<CornholeMatch> section) {
          final List<CornholeMatch> rest = <CornholeMatch>[
            for (final CornholeMatch m in section)
              if (!identical(m, lifted)) m,
          ];
          if (rest.isEmpty) return;
          addHeader(title);
          for (final match in rest) {
            children.add(MatchCard(match: match));
          }
        }

        final int? baskets = queue.baskets;
        addSection(
          baskets == null
              ? 'Playing'
              : 'Playing (${queue.inProgress.length}/$baskets)',
          queue.inProgress,
        );
        addSection('Up next', queue.ready);
        if (queue.waiting.isNotEmpty) {
          children.add(const _QueueBreak());
          addSection('Waiting', queue.waiting);
        }
        addSection('Finished', queue.finished);

        addSection('Byes', queue.walkovers);

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: children,
        );
      },
    );
  }
}

/// The viewer's own match in one line: which match, against whom, and how it
/// went once played.
class _MyMatchLine extends StatelessWidget {
  const _MyMatchLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        width: double.infinity,
        padding: context.appDimensions.paddingCard,
        decoration: BoxDecoration(
          color: context.appColors.surfaceMuted,
          borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        ),
        child: Row(
          children: [
            Icon(
              Icons.sports_score,
              size: 20,
              color: context.gameColors.cornholeAccent,
            ),
            const HorizontalGap.small(),
            Expanded(child: AppText.body(text, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

/// The line between the matches that start at once and those that wait.
class _QueueBreak extends StatelessWidget {
  const _QueueBreak();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Divider(thickness: 2, color: context.appColors.textMuted),
    );
  }
}
