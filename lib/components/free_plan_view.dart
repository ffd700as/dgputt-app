import 'package:dgputt/components/progress/monthly_recap_link.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class FreePlanView extends StatelessWidget {
  const FreePlanView({super.key, this.showMonthlyRecap = false});

  /// Whether to lead with the monthly recap link. Opt-in because this view
  /// gates more than one tab, and the recap belongs on Progress - it's a
  /// progress story, and on Round it would be beside the point.
  final bool showMonthlyRecap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Container(
          height: 60,
          width: 60,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: context.appColors.primary,
            shape: BoxShape.circle,
          ),
          child: const CircleAvatar(
            radius: 40,
            backgroundImage: AssetImage('assets/images/dgp_logo.png'),
          ),
        ),
      ),
      // The recap sits above the pitch: a free player's own numbers are the
      // reason to read on, and sharing them is how they reach other players.
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (showMonthlyRecap) const MonthlyRecapLink(),
          const Flexible(child: SubscribeBody(onlyButton: false)),
        ],
      ),
    );
  }
}
