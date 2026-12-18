import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/compete/match_setup_service.dart';
import 'package:material_ui/material_ui.dart';

/// The vocabulary a match is set up in: sections, headings, the chips a choice
/// is made from, the distance picker, and the opponent list.
///
/// Setting up a match happens in one place now, but these are the pieces that
/// place is built from, and the next screen that has to ask the same kind of
/// question should ask it the same way rather than growing a second dialect.

/// A titled block of the setup form, on its own raised surface.
class MatchSetupCard extends StatelessWidget {
  const MatchSetupCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: context.appDimensions.paddingLarge,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

/// A section title, optionally with an info affordance beside it.
///
/// The rules of a format or a setting are worth a sentence, but not worth the
/// space to state inline on a form the player will fill in many times - so they
/// live one tap away, in the same place every time.
class MatchSetupHeading extends StatelessWidget {
  const MatchSetupHeading(this.label, {super.key, this.info});

  final String label;

  /// Explanation shown when the info icon is tapped. No icon without one.
  final String? info;

  @override
  Widget build(BuildContext context) {
    final heading = AppText.bodySmall(label, fontWeight: FontWeight.bold);
    final info = this.info;
    if (info == null || info.isEmpty) return heading;

    return Row(
      children: [
        heading,
        const HorizontalGap.tiny(),
        InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(label),
              content: Text(info),
              actions: [
                AppButton.ghost(
                  label: 'Close',
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ],
            ),
          ),
          child: Icon(
            Icons.info_outline,
            size: 16,
            color: context.appColors.textMuted,
          ),
        ),
      ],
    );
  }
}

/// One option in a row of mutually exclusive choices.
///
/// [disabled] fades the chip rather than hiding it: a choice the settings rule
/// out - rated against a guest - still has to be visible, or the row silently
/// changes shape and the player can't tell what they're missing.
class MatchChoiceChip extends StatelessWidget {
  const MatchChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.disabled = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.appDimensions.radiusButton);
    final Color borderColor = selected
        ? context.appColors.ctaPrimary
        : context.appColors.textMuted.withValues(alpha: 0.24);
    return Opacity(
      opacity: disabled ? 0.38 : 1.0,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: radius,
        child: Container(
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(
            vertical: context.appSpacing.verticalSm,
            horizontal: context.appSpacing.verticalXs,
          ),
          decoration: BoxDecoration(
            color: selected
                ? context.appColors.ctaPrimary.withValues(alpha: 0.14)
                : context.appColors.background,
            borderRadius: radius,
            border: Border.all(color: borderColor, width: selected ? 2 : 1),
          ),
          child: AppText.bodySmall(
            label,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

/// Distance picker: a styled field that doubles as the anchor for a pulldown
/// menu of the distances that are on offer.
class MatchDistancePicker extends StatelessWidget {
  const MatchDistancePicker({
    super.key,
    required this.label,
    required this.distances,
    required this.indexes,
    required this.selectedIndex,
    required this.onSelected,
  });

  /// What the field is asking, e.g. `Putt from` or `Atle - Starting from`.
  final String label;

  /// The full distance ladder, indexed by rung.
  final List<String> distances;

  /// Which rungs this picker offers - jyly starts higher up than the rest.
  final List<int> indexes;

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static String labelFor(List<String> distances, int index) {
    if (index < 0 || index >= distances.length) return '-';
    return distances[index];
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.appDimensions.radiusButton);
    // The Builder gives the field its own context, which is the anchor the
    // menu is measured from.
    return Builder(
      builder: (anchorContext) => InkWell(
        onTap: () => _showMenu(anchorContext),
        borderRadius: radius,
        child: _field(context, radius),
      ),
    );
  }

  /// Drops the menu out of the chevron: it hangs under the field and is
  /// right-aligned with it, rather than starting at the far-away left edge of
  /// a full-width field.
  Future<void> _showMenu(BuildContext anchorContext) async {
    final RenderBox? anchor = anchorContext.findRenderObject() as RenderBox?;
    final RenderBox? overlay =
        Navigator.of(anchorContext).overlay?.context.findRenderObject()
            as RenderBox?;
    if (anchor == null || overlay == null) return;

    final Offset anchorBottomRight = anchor.localToGlobal(
      anchor.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    // Left past right makes the menu grow leftwards from this edge, so its
    // right edge lands on the field's.
    final RelativeRect position = RelativeRect.fromLTRB(
      anchorBottomRight.dx,
      anchorBottomRight.dy + anchorContext.appSpacing.verticalXs,
      overlay.size.width - anchorBottomRight.dx,
      0,
    );

    final int? picked = await showMenu<int>(
      context: anchorContext,
      position: position,
      initialValue: selectedIndex,
      color: anchorContext.appColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          anchorContext.appDimensions.radiusMedium,
        ),
      ),
      items: [
        for (final int index in indexes)
          PopupMenuItem<int>(
            value: index,
            height: anchorContext.appDimensions.buttonHeightCompact,
            child: Row(
              children: [
                Expanded(
                  child: AppText.body(
                    labelFor(distances, index),
                    fontWeight: index == selectedIndex
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                if (index == selectedIndex)
                  Icon(
                    Icons.check,
                    size: 18,
                    color: anchorContext.appColors.ctaPrimary,
                  ),
              ],
            ),
          ),
      ],
    );

    if (picked != null) onSelected(picked);
  }

  Widget _field(BuildContext context, BorderRadius radius) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.appSpacing.verticalSm,
        vertical: context.appSpacing.verticalSm,
      ),
      decoration: BoxDecoration(
        color: context.appColors.background,
        borderRadius: radius,
        border: Border.all(
          color: context.appColors.textMuted.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: AppText.bodySmall(
              label,
              color: context.appColors.textMuted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const HorizontalGap.small(),
          AppText.body(
            labelFor(distances, selectedIndex),
            fontWeight: FontWeight.bold,
          ),
          const HorizontalGap.tiny(),
          Icon(Icons.expand_more, color: context.appColors.textMuted, size: 18),
        ],
      ),
    );
  }
}

/// The look of a text field on the setup form - the guest name, the search box.
InputDecoration matchSetupFieldDecoration(
  BuildContext context, {
  required String label,
  required IconData icon,
}) {
  return InputDecoration(
    filled: true,
    isDense: true,
    labelText: label,
    prefixIcon: Icon(icon, size: 20),
    prefixIconConstraints: BoxConstraints(
      minWidth: context.appDimensions.buttonHeightCompact,
      minHeight: context.appDimensions.buttonHeightCompact,
    ),
    contentPadding: EdgeInsets.symmetric(
      horizontal: context.appSpacing.verticalSm,
      vertical: context.appSpacing.verticalSm + 2,
    ),
  );
}

/// One selectable opponent: their name, their rating, and whether they're the
/// one picked.
class MatchPlayerCard extends StatelessWidget {
  const MatchPlayerCard({
    super.key,
    required this.user,
    required this.selected,
    required this.onTap,
  });

  final ChallengeableUser user;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Padding(
      padding: EdgeInsets.only(bottom: context.appSpacing.verticalXs),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.appSpacing.verticalSm,
            vertical: context.appSpacing.verticalSm,
          ),
          decoration: BoxDecoration(
            color: context.appColors.background,
            borderRadius: radius,
            border: Border.all(
              color: selected
                  ? context.appColors.ctaPrimary
                  : context.appColors.textMuted.withValues(alpha: 0.12),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: AppText.bodySmall(
                  user.name,
                  fontWeight: FontWeight.bold,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const HorizontalGap.small(),
              AppText.bodySmall(
                '${user.rating}',
                color: context.appColors.textMuted,
              ),
              if (selected) ...[
                const HorizontalGap.tiny(),
                Icon(
                  Icons.check_circle,
                  color: context.appColors.ctaPrimary,
                  size: 18,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A list of opponents to pick from, resolving while it loads and saying so
/// when there is nobody to show.
class MatchPlayerList extends StatelessWidget {
  const MatchPlayerList({
    super.key,
    required this.future,
    required this.emptyLabel,
    required this.selectedUid,
    required this.onSelected,
    this.heading,
    this.pinned,
  });

  final Future<List<ChallengeableUser>>? future;

  /// Shown in place of the list when it resolves to nobody.
  final String emptyLabel;

  final String? selectedUid;
  final ValueChanged<ChallengeableUser> onSelected;

  /// Optional title above the list.
  final String? heading;

  /// A player who leads the list whether or not the query returned them - the
  /// opponent just played is standing right there, and the finished match may
  /// not have reached the recent-opponents index yet.
  final ChallengeableUser? pinned;

  List<ChallengeableUser> _resolve(List<ChallengeableUser> users) {
    final pinned = this.pinned;
    if (pinned == null) return users;
    if (users.any((user) => user.uid == pinned.uid)) return users;
    return <ChallengeableUser>[pinned, ...users];
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ChallengeableUser>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: context.appSpacing.verticalSm,
              ),
              child: const CircularProgressIndicator.adaptive(),
            ),
          );
        }
        final List<ChallengeableUser> users = _resolve(
          snapshot.data ?? const [],
        );
        if (users.isEmpty) {
          return AppText.bodySmall(
            emptyLabel,
            color: context.appColors.textMuted,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (heading != null) ...[
              AppText.bodySmall(heading!, fontWeight: FontWeight.bold),
              const VerticalGap.tiny(),
            ],
            for (final ChallengeableUser user in users)
              MatchPlayerCard(
                user: user,
                selected: user.uid == selectedUid,
                onTap: () => onSelected(user),
              ),
          ],
        );
      },
    );
  }
}
