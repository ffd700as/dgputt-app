import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/screens/league/views/leagues/components/create_league_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class CreateLeague extends StatefulWidget {
  const CreateLeague({super.key});

  @override
  State<CreateLeague> createState() => _CreateLeagueState();
}

class _CreateLeagueState extends State<CreateLeague> {
  @override
  void initState() {
    super.initState();
    Provider.of<RevenueCatProvider>(
      context,
      listen: false,
    ).updatePurchaserStatus();
  }

  @override
  Widget build(BuildContext context) {
    final entitlement = Provider.of<RevenueCatProvider>(context).entitlement;
    final bool hasAccess = entitlement == Entitlement.fullAccess;
    return AppButton.outlined(
      label: 'New league',
      icon: hasAccess ? Icons.add : Icons.lock_outline,
      width: double.infinity,
      onPressed: hasAccess
          ? () => showCreateLeagueForm(context)
          : () => showErrorSnackbar(
              'Oops...',
              'You Need a subscription to add a Competition',
              context,
            ),
    );
  }

  dynamic showCreateLeagueForm(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      height: 0.9,
      header: 'Create New League',
      content: [const CreateLeagueForm()],
    );
  }
}
