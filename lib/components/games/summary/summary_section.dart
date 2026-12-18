import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// A small muted caption over its content. Shared so every section of the
/// post-round summary titles itself the same way.
///
/// Deliberately bare - no card background. Screen space on a phone is scarce,
/// so only [SummaryMilestonesCard] earns a surface/shadow treatment; the rest
/// sit directly on the page like the design reference's stat row and distance
/// strip do.
class SummarySection extends StatelessWidget {
  const SummarySection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText.label(title.toUpperCase(), context: context),
        const VerticalGap.tiny(),
        child,
      ],
    );
  }
}
