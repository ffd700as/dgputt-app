import 'package:dgputt/components/error_snackbar.dart';
import 'package:material_ui/material_ui.dart';

/// What a format screen does when the match it was pushed to start doesn't
/// start.
///
/// Setup lives on the new-match screen now, so a format screen has nothing of
/// its own to fall back to. The honest move is to say so and hand the player
/// back where they came from - the setup they just filled in, still filled in -
/// rather than strand them on an empty screen.
void showMatchStartFailure(BuildContext context) {
  showErrorSnackbar(
    'Match not started',
    'Something went wrong setting up the match. Please try again.',
    context,
  );
  Navigator.of(context).maybePop();
}
