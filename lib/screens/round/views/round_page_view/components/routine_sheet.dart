import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';

void showRoutineSheet(BuildContext context) {
  bottomSheetScrollcontrolled(
    context: context,
    header: 'Putting Routine',
    height: 0.6,
    content: [
      Consumer<ProfileProvider>(
        builder: (context, profile, _) {
          if (profile.isLoading) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }

          final routine = profile.routine;

          if (routine.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: AppText.bodySmall(
                'No putting routine found. Add one in your profile.',
              ),
            );
          }

          return Column(
            children: [
              for (var i = 0; i < routine.length; i++)
                ListTile(
                  leading: CircleAvatar(child: Text('${i + 1}')),
                  title: AppText.bodySmall(
                    routine[i].title,
                    fontWeight: FontWeight.bold,
                  ),
                  subtitle: Text(routine[i].routine),
                ),
            ],
          );
        },
      ),
    ],
  );
}
