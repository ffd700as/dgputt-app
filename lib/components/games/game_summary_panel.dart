import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// Panel shown when a game reaches its finished state.
///
/// Shows the game's [summaryContent] with an optional "Save & Play Again",
/// "Save & Finish", an optional "Save & Share", and "Go Back" actions. Playing
/// again leads when it's offered - it's the most common next step - so it takes
/// the primary style and "Save & Finish" steps down to secondary. When
/// [onSaveAndShare] is provided it saves the round first and then opens the
/// share preview (so a shared card always represents a stored result).
///
/// Every action is disabled while [isLoading] so the finished result can't be
/// mutated or shared while a save is in progress.
class GameSummaryPanel extends StatelessWidget {
  const GameSummaryPanel({
    super.key,
    required this.onSave,
    required this.onGoBack,
    required this.summaryContent,
    this.header,
    this.isLoading = false,
    this.onSaveAndShare,
    this.onSaveAndPlayAgain,
  });

  /// Called when the user taps "Save & Finish".
  final VoidCallback onSave;

  /// Called when the user taps "Go Back" (undo last putt / resume game).
  final VoidCallback onGoBack;

  /// Whether a save operation is in progress. Disables every action.
  final bool isLoading;

  /// Game-specific summary content (scores, scoresheet, etc.).
  final Widget summaryContent;

  /// Optional content pinned above the scrollable [summaryContent], flush
  /// with the app bar and screen edges - the page padding [summaryContent]
  /// gets does not apply here, so a full-bleed hero band can sit directly
  /// under the app bar.
  final Widget? header;

  /// When set, enables the "Save & Share" button: it saves the round and then
  /// opens the share preview.
  final VoidCallback? onSaveAndShare;

  /// When set, enables the "Save & Play Again" button: it saves the round and
  /// then restarts the same game (same setup) at its first score entry.
  final VoidCallback? onSaveAndPlayAgain;

  bool get _canShare => onSaveAndShare != null;

  bool get _canPlayAgain => onSaveAndPlayAgain != null;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final dimensions = context.appDimensions;

    return Column(
      children: [
        if (header != null) header!,

        // Scrollable summary content area. When a header is shown it already
        // sits flush above this, so the usual top page padding would just
        // reopen the gap the header closed - trim it to a minimum instead.
        Expanded(
          child: SingleChildScrollView(
            padding: header == null
                ? dimensions.paddingPage
                : dimensions.paddingPage.copyWith(top: spacing.verticalXs),
            child: summaryContent,
          ),
        ),

        // Action buttons pinned at the bottom.
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(dimensions.radiusSheet),
              topRight: Radius.circular(dimensions.radiusSheet),
            ),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: spacing.verticalSm,
            vertical: spacing.verticalLg,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_canPlayAgain) ...[
                  SizedBox(
                    width: double.infinity,
                    child: AppButton.primary(
                      label: 'Save & Play Again',
                      icon: Icons.replay,
                      onPressed: onSaveAndPlayAgain,
                      isLoading: isLoading,
                    ),
                  ),
                  const VerticalGap.small(),
                ],
                SizedBox(
                  width: double.infinity,
                  // The lead action carries the busy spinner; when playing
                  // again is offered it takes that role and finishing steps
                  // down to a secondary action.
                  child: _canPlayAgain
                      ? AppButton.outlined(
                          label: 'Save & Finish',
                          onPressed: onSave,
                          disabled: isLoading,
                        )
                      : AppButton.primary(
                          label: 'Save & Finish',
                          onPressed: onSave,
                          isLoading: isLoading,
                        ),
                ),
                if (_canShare) ...[
                  const VerticalGap.small(),
                  SizedBox(
                    width: double.infinity,
                    child: AppButton.outlined(
                      label: 'Save & Share',
                      icon: Icons.share,
                      onPressed: onSaveAndShare,
                      disabled: isLoading,
                    ),
                  ),
                ],
                const VerticalGap.large(),
                AppButton.outlined(
                  label: 'Go Back',
                  onPressed: onGoBack,
                  disabled: isLoading,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
