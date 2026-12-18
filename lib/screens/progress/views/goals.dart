import 'package:dgputt/screens/progress/components/daily_streak.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/screens/progress/components/ongoing_goal.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Goals extends StatefulWidget {
  const Goals({super.key});

  @override
  State<Goals> createState() => _GoalsState();
}

class _GoalsState extends State<Goals> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dst = Provider.of<SettingsProvider>(context).dst;
    final totalUserData = Provider.of<ProgressProvider>(context).totalUserData;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Column(
      children: [
        Expanded(
          child: ListView(
            children: [
              DailyStreak(totalUserData: totalUserData),
              const VerticalGap.small(),
              Container(
                margin: EdgeInsets.symmetric(
                  horizontal: context.appView.logicalWidth * 0.02,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: context.appColors.successMuted,
                ),
                child: OngoingGoal(
                  dst: dst,
                  type: 'day',
                  uid: uid,
                  totalUserData: totalUserData,
                  animationDuration: 800,
                ),
              ),
              const VerticalGap.small(),
              Container(
                margin: EdgeInsets.symmetric(
                  horizontal: context.appView.logicalWidth * 0.02,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: context.gameColors.shuffle.withValues(alpha: 0.1),
                ),
                child: OngoingGoal(
                  dst: dst,
                  type: 'month',
                  uid: uid,
                  totalUserData: totalUserData,
                  animationDuration: 1400,
                ),
              ),
              const VerticalGap.small(),
              Container(
                margin: EdgeInsets.symmetric(
                  horizontal: context.appView.logicalWidth * 0.02,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: context.gameColors.jyly.withValues(alpha: 0.1),
                ),
                child: OngoingGoal(
                  dst: dst,
                  type: 'jyly',
                  uid: uid,
                  totalUserData: totalUserData,
                  animationDuration: 1000,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
