import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/putt_check_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Asks for the player's TechDisc token.
class PuttCheckConnect extends StatefulWidget {
  const PuttCheckConnect({super.key});

  @override
  State<PuttCheckConnect> createState() => _PuttCheckConnectState();
}

class _PuttCheckConnectState extends State<PuttCheckConnect> {
  final TextEditingController _token = TextEditingController();

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final check = context.watch<PuttCheckProvider>();
    return ListView(
      padding: context.appDimensions.paddingPage,
      children: [
        AppText.heading2('Connect your TechDisc', context: context),
        const VerticalGap.small(),
        AppText.body(
          'See the speed, spin and angles of every putt, and how your makes '
          'differ from your misses.',
          context: context,
        ),
        const VerticalGap.large(),
        for (final (index, step) in const [
          'You need a TechDisc Play or Premium plan.',
          'In TechDisc, open Settings and copy your Play API Token.',
          'Paste it here. It works for 60 days and stays on this phone.',
        ].indexed) ...[
          AppText.body('${index + 1}. $step', context: context),
          const VerticalGap.small(),
        ],
        const VerticalGap.medium(),
        TextField(
          controller: _token,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'Play API Token'),
          onSubmitted: check.connect,
        ),
        if (check.message case final message?) ...[
          const VerticalGap.small(),
          AppText.bodySmall(
            message,
            context: context,
            color: context.appColors.error,
          ),
        ],
        const VerticalGap.medium(),
        AppButton.primary(
          label: 'Connect',
          isLoading: check.busy,
          onPressed: () => check.connect(_token.text),
        ),
      ],
    );
  }
}
