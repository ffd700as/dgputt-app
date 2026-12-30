import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/providers/putt_check_provider.dart';
import 'package:dgputt/screens/putt_check/widgets/putt_check_connect.dart';
import 'package:dgputt/screens/putt_check/widgets/putt_check_putting.dart';
import 'package:dgputt/screens/putt_check/widgets/putt_check_result.dart';
import 'package:dgputt/screens/putt_check/widgets/putt_check_start.dart';
import 'package:dgputt/services/putt_check/putt_check_service.dart';
import 'package:dgputt/services/putt_check/techdisc_token_store.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// 20 putts with a TechDisc from one distance, comparing the makes with the
/// misses.
class PuttCheckScreen extends StatelessWidget {
  const PuttCheckScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final uid = FirebaseAuth.instance.currentUser!.uid;
        return PuttCheckProvider(
          tokens: TechDiscTokenStore(uid),
          service: PuttCheckService(uid),
        )..load();
      },
      child: const PuttCheckBody(),
    );
  }
}

class PuttCheckBody extends StatelessWidget {
  const PuttCheckBody({super.key});

  @override
  Widget build(BuildContext context) {
    final check = context.watch<PuttCheckProvider>();
    final unsaved = check.putts.isNotEmpty && !check.saved;

    return PopScope(
      canPop: !unsaved,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmLeave(context);
        if (leave && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: context.appColors.background,
        appBar: AppBar(
          title: AppText.heading2('Putt check', context: context),
          actions: [
            if (check.stage == PuttCheckStage.chooseDistance)
              AppButton.text(onPressed: check.disconnect, label: 'Disconnect'),
          ],
        ),
        body: SafeArea(
          child: switch (check.stage) {
            PuttCheckStage.loading => const Center(
              child: CircularProgressIndicator(),
            ),
            PuttCheckStage.connect => const PuttCheckConnect(),
            PuttCheckStage.chooseDistance => const PuttCheckStart(),
            PuttCheckStage.putting => const PuttCheckPutting(),
            PuttCheckStage.finished => const PuttCheckFinished(),
          },
        ),
      ),
    );
  }

  Future<bool> _confirmLeave(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: AppText.heading2('Leave without saving?', context: context),
          content: AppText.body(
            'This putt check will be lost.',
            context: context,
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(dialog, false),
              label: 'Stay',
            ),
            AppButton.destructive(
              onPressed: () => Navigator.pop(dialog, true),
              label: 'Leave',
            ),
          ],
        ),
      ) ??
      false;
}
