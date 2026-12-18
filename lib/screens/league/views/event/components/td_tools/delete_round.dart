import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class DeleteRound extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;
  final PageController pageController;
  final void Function(int newPageIndex) updatePageIndex;

  const DeleteRound({
    super.key,
    required this.value,
    required this.index,
    required this.pageController,
    required this.updatePageIndex,
  });

  @override
  Widget build(BuildContext context) {
    bool canDelete = value.canDeleteRound(index + 1);
    bool roundFinished = value.roundFinished(index);
    return IconButton(
      icon: Icon(
        Icons.delete,
        color: canDelete
            ? context.appColors.error
            : context.appColors.textPrimary.withValues(alpha: 0.5),
        size: 20,
      ),
      disabledColor: context.appColors.textPrimary.withValues(alpha: 0.5),
      onPressed: () {
        if (canDelete) {
          deleteRoundDialog(context, index, value);
        } else if (value.rounds == 1) {
          showErrorSnackbar(
            'Can\'t be deleted',
            'You can\'t delete Round 1',
            context,
          );
        } else if (value.currentRound == 0) {
          showErrorSnackbar(
            'Can\'t be deleted',
            'You can\'t delete a paused round',
            context,
          );
        } else if (roundFinished) {
          showErrorSnackbar(
            'Can\'t be deleted',
            'Finished Rounds can\'t be deleted',
            context,
          );
        } else {
          showErrorSnackbar(
            'Can\'t be deleted',
            'Rounds with registered putts can\'t be deleted',
            context,
          );
        }
      },
    );
  }

  dynamic deleteRoundDialog(
    BuildContext context,
    int index,
    LeagueEventProvider value,
  ) {
    showDefaultDialog(
      context: context,
      title: 'Delete Round',
      content: Text('Are you sure you want to delete Round ${index + 1}?'),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: Text(
            'Cancel',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.secondary),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(backgroundColor: context.appColors.error),
          onPressed: () async {
            // Deleting the round removes the page this button sits on, so the
            // widget is unmounted before the delete returns. The navigator is
            // taken now, otherwise the loading dialog is never closed.
            final NavigatorState navigator = Navigator.of(context);
            navigator.pop();
            int newPageIndex = index > 0 ? index - 1 : 0;
            updatePageIndex(newPageIndex);

            showLoadingDialog(
              context: context,
              title: 'Deleting Round',
              spinnerColor: context.appColors.error,
            );

            try {
              await value.deleteRoundFromEvent();
            } finally {
              navigator.pop(); // close loading dialog
            }
          },
          child: Text(
            'Delete',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.surface),
          ),
        ),
      ],
    );
  }
}
