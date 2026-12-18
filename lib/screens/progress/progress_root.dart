import 'package:dgputt/models/environment.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/providers/environment_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/components/free_plan_view.dart';
import 'package:dgputt/screens/progress/progress_view.dart';
import 'package:dgputt/utils/check_connection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class ProgressRoot extends StatefulWidget {
  const ProgressRoot({super.key});

  @override
  State<ProgressRoot> createState() => _ProgressRootState();
}

class _ProgressRootState extends State<ProgressRoot> {
  @override
  void initState() {
    super.initState();
    checkConnection(context);
    Provider.of<RevenueCatProvider>(
      context,
      listen: false,
    ).updatePurchaserStatus();
  }

  @override
  Widget build(BuildContext context) {
    final entitlement = Provider.of<RevenueCatProvider>(context).entitlement;
    final isDev =
        Provider.of<EnvironmentProvider>(context).currentEnv == Environment.dev;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: context.appColors.primary,
        body: entitlement == Entitlement.fullAccess || isDev
            ? const ProgressView()
            : const FreePlanView(showMonthlyRecap: true),
      ),
    );
  }
}
