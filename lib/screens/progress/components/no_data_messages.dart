import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class NoPuttingYetMessage extends StatelessWidget {
  const NoPuttingYetMessage({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: context.appColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body('No putting yet?', fontWeight: FontWeight.bold),
          AppText.bodySmall(
            'It looks like you\'re just getting started!\nAs you engage and progress your putting in dgputt, your stats and achievements will appear here.\nDive in and let your journey begin!🥏 🌟',
          ),
        ],
      ),
    );
  }
}

class NoDataFound extends StatelessWidget {
  const NoDataFound({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body('No Data Found', fontWeight: FontWeight.bold),
          AppText.bodySmall(
            'You haven\'t played this game yet.\nOnce you do, your performance insights will be displayed here.\nTime to get in the game!🥏 🚀',
          ),
        ],
      ),
    );
  }
}

class UnderDevelopmentMessage extends StatelessWidget {
  const UnderDevelopmentMessage({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: context.appColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body('Under Construction', fontWeight: FontWeight.bold),
          AppText.bodySmall(
            'This section is currently in the works!🚧\nWe\'re crafting a richer experience for you. Stay tuned for updates and dive into the other sections for now!✌️',
          ),
        ],
      ),
    );
  }
}
