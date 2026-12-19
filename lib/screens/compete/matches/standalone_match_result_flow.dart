import 'dart:async';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/screens/compete/matches/widgets/compete_match_result_screen.dart';
import 'package:material_ui/material_ui.dart';

class StandaloneMatchResultFlowController {
  bool isPreparingPreview = false;
  bool isDialogOpen = false;
  bool didAutoOpenFinalizedResult = false;
  bool suppressAutoPreview = false;

  void queuePreviewIfNeeded({
    required State<dynamic> state,
    required bool canOpenPreview,
    required bool isFinishing,
    required Future<void> Function() openPreview,
  }) {
    if (!_canQueuePreview(
      state: state,
      canOpenPreview: canOpenPreview,
      isFinishing: isFinishing,
    )) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_canQueuePreview(
        state: state,
        canOpenPreview: canOpenPreview,
        isFinishing: isFinishing,
      )) {
        return;
      }
      unawaited(openPreview());
    });
  }

  Future<void> dismissDialogIfNeeded({required State<dynamic> state}) async {
    if (!isPreparingPreview && !isDialogOpen) {
      return;
    }

    final DateTime prepareDeadline = DateTime.now().add(
      const Duration(milliseconds: 600),
    );
    while (state.mounted &&
        DateTime.now().isBefore(prepareDeadline) &&
        isPreparingPreview &&
        !isDialogOpen) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }

    if (!state.mounted || !isDialogOpen) {
      return;
    }

    await Navigator.of(state.context, rootNavigator: true).maybePop();

    final DateTime closeDeadline = DateTime.now().add(
      const Duration(milliseconds: 600),
    );
    while (state.mounted &&
        DateTime.now().isBefore(closeDeadline) &&
        isDialogOpen) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  }

  Future<CompeteMatchResultAction?> openPreview({
    required State<dynamic> state,
    required void Function(VoidCallback fn) updateState,
    required bool canOpenPreview,
    required Future<CompeteMatchResultData> Function() buildPreview,
    required Future<CompeteMatchResultData?> Function()? onCompleteMatch,
    required String loadErrorMessage,
  }) async {
    if (!state.mounted ||
        !canOpenPreview ||
        isPreparingPreview ||
        isDialogOpen) {
      return null;
    }

    updateState(() {
      isPreparingPreview = true;
    });

    CompeteMatchResultAction? action;
    try {
      final CompeteMatchResultData preview = await buildPreview();
      if (!state.mounted) return null;

      isDialogOpen = true;
      action = await showCompeteMatchResultDialog(
        context: state.context,
        result: preview,
        onCompleteMatch: onCompleteMatch,
      );
    } catch (_) {
      if (state.mounted) {
        ScaffoldMessenger.of(
          state.context,
        ).showSnackBar(SnackBar(content: AppText.bodySmall(loadErrorMessage)));
      }
      return null;
    } finally {
      if (state.mounted) {
        updateState(() {
          isPreparingPreview = false;
        });
      }
      isDialogOpen = false;
    }

    return action;
  }

  Future<CompeteMatchResultAction?> openFinalizedResult({
    required State<dynamic> state,
    required Future<CompeteMatchResultData?> Function() finalizeMatch,
    required Future<CompeteMatchResultAction?> Function(
      CompeteMatchResultData fallbackResult,
    )
    openResultScreen,
    required CompeteMatchResultData fallbackResult,
  }) async {
    if (!state.mounted) {
      return null;
    }

    try {
      await dismissDialogIfNeeded(state: state);
      if (!state.mounted) {
        return null;
      }

      final CompeteMatchResultData? finalizedResult = await finalizeMatch();
      if (!state.mounted) {
        return null;
      }

      isDialogOpen = true;
      return await openResultScreen(finalizedResult ?? fallbackResult);
    } catch (_) {
      if (!state.mounted) {
        return null;
      }

      isDialogOpen = true;
      return await openResultScreen(fallbackResult);
    } finally {
      isDialogOpen = false;
    }
  }

  void resetForNonTerminalOutcome({
    required State<dynamic> state,
    required bool hasTerminalOutcome,
  }) {
    if (hasTerminalOutcome) {
      return;
    }

    suppressAutoPreview = false;
    didAutoOpenFinalizedResult = false;

    if (!isPreparingPreview && !isDialogOpen) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!state.mounted) {
        return;
      }
      unawaited(dismissDialogIfNeeded(state: state));
    });
  }

  bool _canQueuePreview({
    required State<dynamic> state,
    required bool canOpenPreview,
    required bool isFinishing,
  }) {
    return state.mounted &&
        canOpenPreview &&
        !suppressAutoPreview &&
        !isFinishing &&
        !isPreparingPreview &&
        !isDialogOpen;
  }
}
