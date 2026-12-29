import 'dart:async';

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/profile_data.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/screens/putting_lab/add_putter_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Picks the putter shown on the profile, among the putters the player owns.
class FavouritePutterScreen extends StatefulWidget {
  const FavouritePutterScreen({
    super.key,
    required this.selectedId,
    required this.onPick,
  });

  final String? selectedId;

  /// Null for no favourite.
  final Future<void> Function(FavouritePutter?) onPick;

  @override
  State<FavouritePutterScreen> createState() => _FavouritePutterScreenState();
}

class _FavouritePutterScreenState extends State<FavouritePutterScreen> {
  late String? _selected = widget.selectedId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PuttingLabProvider>().load();
    });
  }

  Future<void> _pick(Putter? putter) async {
    final String? before = _selected;
    setState(() => _selected = putter?.id);
    try {
      await widget.onPick(
        // A nickname is the player's own business.
        putter == null
            ? null
            : FavouritePutter(id: putter.id, name: putter.fullName),
      );
    } on TimeoutException {
      // It stays in line and goes through later.
      if (!mounted) return;
      showErrorSnackbar(
        'Not saved yet',
        'Keep the app open until you are online again.',
        context,
      );
    } catch (e) {
      debugPrint('Favourite putter not saved: $e');
      if (!mounted) return;
      setState(() => _selected = before);
      showErrorSnackbar(
        'Favourite putter not saved',
        'Check your connection and try again.',
        context,
      );
    }
  }

  Future<void> _add(PuttingLabProvider lab) async {
    final String? id = await Navigator.push(
      context,
      MaterialPageRoute<String>(
        builder: (_) =>
            AddPutterScreen(catalog: lab.catalog, onAdd: lab.addPutter),
      ),
    );
    if (id != null && mounted) await _pick(lab.putter(id));
  }

  @override
  Widget build(BuildContext context) {
    final PuttingLabProvider lab = context.watch<PuttingLabProvider>();
    return Scaffold(
      appBar: AppBar(title: AppText.heading2('Favourite putter')),
      body: SafeArea(
        child: lab.loaded
            ? LabPage(
                buttons: [
                  AppButton.primary(
                    label: 'Add a putter',
                    icon: Icons.add,
                    onPressed: () => _add(lab),
                  ),
                ],
                children: [
                  AppText.bodySmall('Other players can see it.'),
                  const VerticalGap.medium(),
                  for (final Putter? p in [null, ...lab.putters])
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: context.appSpacing.verticalSm,
                      ),
                      child: Semantics(
                        button: true,
                        selected: p?.id == _selected,
                        child: LabCard(
                          onTap: () => _pick(p),
                          child: Row(
                            children: [
                              Expanded(
                                child: AppText.body(p?.fullName ?? 'None'),
                              ),
                              Icon(
                                p?.id == _selected
                                    ? Icons.check_circle
                                    : Icons.circle_outlined,
                                color: p?.id == _selected
                                    ? context.appColors.ctaPrimary
                                    : context.appColors.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              )
            : lab.failed
            ? LabLoadFailed(what: 'your putters', onRetry: lab.load)
            : const Center(child: CircularProgressIndicator.adaptive()),
      ),
    );
  }
}
