import 'package:dgputt/components/default_buttons.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/enter_pin_dialog.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/division_selection_dialog.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/register_score_view.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/what_now/what_now.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/join_group_view.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/join_pair_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/paused_event.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/screens/league/views/event/cornhole/cornhole_register_score.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/services/league/bracket_match_context_service.dart';

// --- Local helpers to keep build() tidy ---
bool _canShowRegisterScore(LeagueEventProvider v) {
  if (!v.registered || v.finished || !v.ongoing) return false;
  if (!_hasAssignedTeam(v)) return false;
  if (v.eventType != EventType.flex) return true; // classic/team → ok
  // Flex: after the end time only a round already under way can be finished.
  if (v.flexWindowClosed && !v.playerRoundUnderWay) return false;
  if (v.activeEvent?.allowsGrouping != true) return true; // no grouping → ok
  if (v.uid == null) return false;
  final int roundIndex = v.currentPlayerRound - 1;
  return v.canStartScoringFor(
    uid: v.uid!,
    roundIndex: roundIndex,
    isAdmin: false,
  );
}

bool _hasAssignedTeam(LeagueEventProvider v) {
  if (!v.isDoubles) return true;
  final String? id = v.uid;
  if (id == null) return false;
  return v.pairIdForUid(id) != null;
}

bool _needsTeamAssignment(LeagueEventProvider v) {
  return v.isDoubles &&
      v.registered &&
      !v.finished &&
      (v.uid != null) &&
      !_hasAssignedTeam(v);
}

bool _shouldShowJoinGroup(LeagueEventProvider v) {
  if (v.eventType != EventType.flex) return false;
  if (v.activeEvent?.allowsGrouping != true) return false;
  if (!v.registered || v.finished) return false;
  if (v.flexWindowClosed) return false;
  final String? id = v.uid;
  if (id == null) return false;
  final int roundIndex = v.currentPlayerRound - 1;
  return !v.isPlayerInGroup(id, roundIndex: roundIndex);
}

bool _shouldShowChoosePartner(LeagueEventProvider v) {
  if (!v.isDoubles) return false;
  // Random and floating teams are both drawn for the player, never chosen.
  if (v.doublesPairingMode != DoublesPairingMode.manual) return false;
  if (!v.registered || v.finished) return false;
  final String? id = v.uid;
  if (id == null) return false;
  return v.pairIdForUid(id) == null;
}

bool _needsMorePlayers(LeagueEventProvider v, bool isFlexEvent) {
  if (!isFlexEvent) return false;
  if (v.activeEvent?.allowsGrouping != true) return false;
  final int? minSize = v.activeEvent?.minGroupSize;
  if (minSize == null) return false;
  if (v.uid == null) return false;
  final int roundIndex = v.currentPlayerRound - 1;
  // Must already be placed in a group; otherwise "Join group" covers it.
  if (!v.isPlayerInGroup(v.uid!, roundIndex: roundIndex)) return false;
  // If user cannot start scoring (and all other high-level checks passed), treat it as waiting for players.
  final bool canStart = v.canStartScoringFor(
    uid: v.uid!,
    roundIndex: roundIndex,
    isAdmin: false,
  );
  return !canStart;
}

bool _cornholeRoundReadyForUser(LeagueEventProvider v, int roundIndex) {
  if (v.eventFormat != EventFormat.cornhole) return true;
  final String? id = v.uid;
  if (id == null) return false;
  if (v.eventType == EventType.bracket) {
    final int currentRound = v.currentRound;
    if (currentRound <= 0) return false;
    final int currentRoundIndex = currentRound - 1;
    if (v.playerHasWalkoverInRound(currentRoundIndex, id)) return true;
    return v.getActiveMatchForPlayer(id, currentRound) != null;
  }
  if (v.currentUserHasWalkoverInRound(roundIndex)) return true;
  return v.getActiveMatchForPlayer(id, roundIndex + 1) != null;
}

Future<void> _joinWithDivision(
  BuildContext context,
  LeagueEventProvider provider,
) async {
  final String? uid = provider.uid;
  if (uid == null) return;
  String? division;
  if (provider.divisionsEnabled && !provider.isDoubles) {
    division = await pickDivisionForEvent(context: context, provider: provider);
    if (division == null) {
      return;
    }
  }
  await provider.joinEvent(
    uid,
    false,
    false,
    provider.rounds,
    division: division,
  );
}

Widget _buildRegisterOrJoinButton(
  BuildContext context,
  LeagueEventProvider v,
  bool isFlexEvent,
) {
  if (_shouldShowChoosePartner(v)) {
    return ActionButton(
      text: 'Choose partner',
      color: context.appColors.secondary,
      press: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const JoinPairView()),
      ),
    );
  }
  if (_needsTeamAssignment(v)) {
    return ActionButton(
      text: v.isFloatingTeams
          ? 'Waiting for the next team draw'
          : 'Waiting for team assignment',
      color: context.appColors.surfaceMuted,
      press: null,
    );
  }
  // If grouping is enabled for Flex and player has no group yet → Join Group
  if (_shouldShowJoinGroup(v)) {
    return ActionButton(
      text: 'Join group',
      color: context.appColors.secondary,
      press: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const JoinGroupView()),
      ),
    );
  }

  // Groups are drawn but this player is not in one (e.g. joined late):
  // the TD has to place them before they can score.
  if (v.isWaitingForGroup(v.uid, v.playerScoreRoundIndex)) {
    return ActionButton(
      text: 'Waiting for group assignment',
      color: context.appColors.surfaceMuted,
      press: null,
    );
  }

  final bool isCornhole = v.eventFormat == EventFormat.cornhole;
  final int computedRound = isFlexEvent
      ? (v.currentPlayerRound - 1)
      : (v.currentRound - 1);
  final int roundIndex = computedRound < 0 ? 0 : computedRound;
  final bool cornholeRoundReady = _cornholeRoundReadyForUser(v, roundIndex);
  final bool bracketMatchFinished =
      v.eventType == EventType.bracket &&
      v.currentUserBracketMatchFinished(roundIndex) &&
      // With statistics missing, the player can go back and confirm again.
      !(BracketMatchContextService.currentMatch(
            provider: v,
            roundIndex: roundIndex,
          )?.statsPending ??
          false);
  final bool bracketEliminated =
      v.eventType == EventType.bracket && v.currentUserEliminatedFromBracket();

  if (isCornhole && !cornholeRoundReady) {
    return ActionButton(
      text: 'Waiting for matches',
      color: context.appColors.surfaceMuted,
      press: null,
    );
  }

  // Cornhole walkover handling
  final String? currentUid = v.uid;
  final bool isBracketWalkover =
      v.eventType == EventType.bracket &&
      currentUid != null &&
      v.currentRound > 0 &&
      v.playerHasWalkoverInRound(v.currentRound - 1, currentUid);
  if (isBracketWalkover) {
    return ActionButton(
      text: 'Walkover',
      color: context.appColors.surfaceMuted,
      press: null,
    );
  }

  if (isCornhole) {
    LeagueEventProvider? lep;
    try {
      lep = context.read<LeagueEventProvider>();
    } catch (_) {
      lep = null;
    }
    final bool isWalkover =
        lep?.currentUserHasWalkoverInRound(roundIndex) ?? false;
    if (isWalkover) {
      return ActionButton(
        text: 'Walkover',
        color: context.appColors.surfaceMuted,
        press: null,
      );
    }
  }

  if (_needsMorePlayers(v, isFlexEvent)) {
    return ActionButton(
      text: 'Waiting for players',
      color: context.appColors.surfaceMuted,
      press: null,
    );
  }

  if (bracketMatchFinished) {
    return ActionButton(
      text: 'Match finished',
      color: context.appColors.surfaceMuted,
      press: null,
    );
  }
  if (bracketEliminated && v.ongoing && !v.finished) {
    return ActionButton(
      text: 'Eliminated',
      color: context.appColors.surfaceMuted,
      press: null,
    );
  }

  return ActionButton(
    text: v.rounds == 1
        ? 'Enter score'
        : isFlexEvent
        ? 'Enter Score R${v.currentPlayerRound}'
        : 'Enter Score R${v.currentRound}',
    press:
        v.ongoing &&
            !v.checkedOut &&
            v.checkedIn &&
            _hasAssignedTeam(v) &&
            (!isCornhole || cornholeRoundReady)
        ? () {
            if (!isCornhole) {
              v.preparePlayerRegisterScoreContext();
            }
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => isCornhole
                    ? const CornholeRegisterScore()
                    : const RegisterScoreView(),
              ),
            );
          }
        : null,
    color: context.appColors.success,
  );
}

bool _canShowUnregister(LeagueEventProvider v) {
  return !v.finished &&
      !v.started &&
      v.regOpen &&
      !v.ongoing &&
      v.registered &&
      (!v.checkedIn || !v.checkIn);
}

bool _canShowRegister(LeagueEventProvider v) {
  final int? limit = v.activeEvent?.limit;
  final bool rosterGate = (v.eventType == EventType.bracket)
      ? true
      : v.players.isNotEmpty;
  return !v.finished &&
      !v.flexWindowClosed &&
      v.regOpen &&
      !v.registered &&
      rosterGate &&
      (limit == null || v.players.length < limit);
}

bool _canShowDnf(LeagueEventProvider v) {
  return v.registered && v.ongoing;
}

bool _canShowCheckIn(LeagueEventProvider v) {
  // Before start: only show during the timer window (v.showCheckIn).
  // After start/ongoing: keep it visible until the player checks in (unless finished).
  final bool beforeStart = !v.started && !v.ongoing;
  final bool allowNow = beforeStart ? v.showCheckIn : true;
  return v.playerCanCheckInThemselves &&
      v.registered &&
      !v.finished &&
      !v.checkedIn &&
      allowNow;
}

/// Confirms a player's check-in while they wait for the start. Events
/// without check-in check everyone in on registering, so it says nothing there.
bool _showCheckedInStatus(LeagueEventProvider v) {
  return v.checkInMode.requiresCheckIn &&
      v.registered &&
      v.checkedIn &&
      !v.checkedOut &&
      !v.started &&
      !v.ongoing &&
      !v.finished;
}

class ActionButtons extends StatelessWidget {
  final bool isAdmin;
  final bool usePin;

  const ActionButtons({super.key, required this.isAdmin, required this.usePin});

  @override
  Widget build(BuildContext context) {
    return Selector<LeagueEventProvider, ActionButtonsState>(
      selector: (context, v) => ActionButtonsState(
        showUnreg: _canShowUnregister(v),
        showReg: _canShowRegister(v),
        showDnf: _canShowDnf(v),
        showJoinGroup: _shouldShowJoinGroup(v),
        showRegisterScore: _canShowRegisterScore(v),
        showCheckIn: _canShowCheckIn(v),
        v: v,
      ),
      builder: (context, state, child) {
        final bool isFlexEvent = state.v.eventType == EventType.flex;
        return Row(
          mainAxisAlignment: state.showCheckIn && state.v.checkedIn
              ? MainAxisAlignment.center
              : MainAxisAlignment.spaceBetween,
          children: [
            () {
              // Primary left-side content chooser
              if (state.v.registered &&
                  !state.showCheckIn &&
                  !state.showRegisterScore &&
                  !state.v.finished &&
                  !state.v.started) {
                final bool allowPreStartPartner =
                    state.v.eventFormat == EventFormat.stormputt;
                if (allowPreStartPartner && _shouldShowChoosePartner(state.v)) {
                  return _buildRegisterOrJoinButton(
                    context,
                    state.v,
                    isFlexEvent,
                  );
                }
                return WhatNow(v: state.v);
              }

              if (state.v.registered &&
                  !state.showCheckIn &&
                  !state.showRegisterScore &&
                  !state.v.finished &&
                  state.v.started &&
                  !state.v.ongoing) {
                return ActionButton(
                  text: 'Event paused',
                  color: context.appColors.secondary,
                  press: () => PausedEvent.show(context),
                );
              }

              if (state.showCheckIn) {
                return ActionButton(
                  text: !state.v.checkedIn
                      ? 'Check In'
                      : 'Warm up & wait for start',
                  color: context.appColors.secondary,
                  press: state.v.checkedIn
                      ? null
                      : () async => state.v.playerCheckInOut(),
                );
              }

              // Primary action: Join group or Register score (or Waiting when below min group size)
              // Join group should be available even after the event has started,
              // as long as the player is registered and not yet in a group.
              if (_shouldShowChoosePartner(state.v) ||
                  _needsTeamAssignment(state.v)) {
                return _buildRegisterOrJoinButton(
                  context,
                  state.v,
                  isFlexEvent,
                );
              }
              final bool wantsJoin = state.showJoinGroup;
              final bool wantsScore = state.showRegisterScore;
              if (wantsJoin || wantsScore) {
                if (wantsJoin) {
                  return _buildRegisterOrJoinButton(
                    context,
                    state.v,
                    isFlexEvent,
                  );
                }
                // Score path only when the round isn't already finished for the player
                final int targetRound = isFlexEvent
                    ? (state.v.currentPlayerRound - 1)
                    : (state.v.currentRound - 1);
                final int safeRound = targetRound < 0 ? 0 : targetRound;
                final bool playerNotFinished = !state.v.playerRoundFinished(
                  safeRound,
                );
                if (playerNotFinished) {
                  return _buildRegisterOrJoinButton(
                    context,
                    state.v,
                    isFlexEvent,
                  );
                }
              }

              // Flex past its end time: no new rounds, results come when the
              // TD finishes the event.
              if (isFlexEvent &&
                  state.v.registered &&
                  !state.v.finished &&
                  state.v.flexWindowClosed) {
                return ActionButton(
                  text: 'Ended, results pending',
                  color: context.appColors.surfaceMuted,
                  press: null,
                );
              }

              // If scoring isn't available yet due to minimum group size, show inactive button
              if (isFlexEvent && _needsMorePlayers(state.v, isFlexEvent)) {
                return ActionButton(
                  text: 'Waiting for players',
                  color: context.appColors.surfaceMuted,
                  press: null,
                );
              }

              return Container();
            }(),
            Row(
              children: [
                if (_showCheckedInStatus(state.v)) ...[
                  Icon(
                    Icons.check_circle,
                    size: 18,
                    color: context.appColors.success,
                  ),
                  const HorizontalGap.tiny(),
                  AppText.bodySmall(
                    'Checked in',
                    fontWeight: FontWeight.bold,
                    color: context.appColors.success,
                  ),
                ],
                state.showReg
                    ? ActionButton(
                        text: 'Register',
                        color: context.appColors.secondary,
                        press: usePin
                            ? () => showDialog(
                                context: context,
                                builder: (_) => EnterPinDialog(
                                  leagueEventProvider: state.v,
                                ),
                              )
                            : () => _joinWithDivision(context, state.v),
                      )
                    : Container(),
              ],
            ),
          ],
        );
      },
    );
  }
}

class ActionButtonsState {
  final bool showUnreg;
  final bool showReg;
  final bool showDnf;
  final bool showRegisterScore;
  final bool showCheckIn;
  final bool showJoinGroup;
  final LeagueEventProvider v;

  ActionButtonsState({
    required this.showUnreg,
    required this.showReg,
    required this.showDnf,
    required this.showRegisterScore,
    required this.showCheckIn,
    required this.showJoinGroup,
    required this.v,
  });
}

class ConfirmDialog extends StatelessWidget {
  final String title, content, confirmText;
  final Function()? onConfirm;

  const ConfirmDialog({
    super.key,
    required this.title,
    required this.content,
    required this.confirmText,
    this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.secondary),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(backgroundColor: context.appColors.error),
          onPressed: () {
            onConfirm!();
            Navigator.pop(context);
          },
          child: AppText.body(
            confirmText,
            fontWeight: FontWeight.bold,
            color: context.appColors.onSecondary,
          ),
        ),
      ],
    );
  }
}
