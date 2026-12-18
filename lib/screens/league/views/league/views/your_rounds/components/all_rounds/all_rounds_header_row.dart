import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_text.dart';

class AllRoundsHeaderRow extends StatelessWidget {
  const AllRoundsHeaderRow({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<YourRoundsProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.0),
          child: ListHeader(text: 'All Rounds'),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: context.appSpacing.verticalSm,
            runSpacing: context.appSpacing.verticalSm,
            children: [
              AppText.body('Sort by ', context: context),
              InkWell(
                onTap: () => provider.setFilter('Score'),
                child: Chip(
                  label: AppText.body('Score', context: context),
                  backgroundColor: provider.filter == 'Score'
                      ? context.appColors.successMutedStrong
                      : context.gameColors.stormputt.withValues(alpha: 0.3),
                ),
              ),
              InkWell(
                onTap: () => provider.setFilter('Date'),
                child: Chip(
                  label: AppText.body('Date', context: context),
                  backgroundColor: provider.filter == 'Date'
                      ? context.appColors.successMutedStrong
                      : context.gameColors.stormputt.withValues(alpha: 0.3),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
