import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Widget for sending a push notification message to all registered players.
/// Used by league admins from the TD Tools section.
class SendMessageToPlayers extends StatefulWidget {
  const SendMessageToPlayers({super.key});

  @override
  State<SendMessageToPlayers> createState() => _SendMessageToPlayersState();
}

class _SendMessageToPlayersState extends State<SendMessageToPlayers> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    if (!_formKey.currentState!.validate()) return;

    final eventProvider = context.read<LeagueEventProvider>();
    final leagueProv = context.read<ActiveLeagueProvider?>();
    final leagueId = leagueProv?.activeLeague?.id;
    final eventId = eventProvider.activeEvent?.id;

    if (leagueId == null || eventId == null) {
      showErrorSnackbar('Error', 'Could not identify event', context);
      return;
    }

    // Capture values before clearing
    final messageTitle = _titleController.text.trim();
    final messageBody = _bodyController.text.trim();

    setState(() => _isSending = true);

    // Show immediate success feedback - don't wait for all messages to send
    showSuccessSnackbar(
      'Sending Message',
      'Your message is being sent to players...',
      context,
    );

    // Clear form and close immediately for better UX
    _titleController.clear();
    _bodyController.clear();
    Navigator.of(context).pop();

    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'sendEventMessage',
      );

      // Fire the request - we've already shown success feedback
      callable
          .call({
            'leagueId': leagueId,
            'eventId': eventId,
            'title': messageTitle,
            'body': messageBody,
          })
          .then((result) {
            // Optional: Log result for debugging
            debugPrint('Message sent: ${result.data}');
          })
          .catchError((e) {
            // Log error but don't show to user since we already showed success
            debugPrint('Error sending message: $e');
          });
    } catch (e) {
      debugPrint('Error calling sendEventMessage: $e');
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Info text
          Container(
            padding: context.appDimensions.paddingCard,
            decoration: BoxDecoration(
              color: context.appColors.info.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(
                context.appDimensions.radiusCard,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: context.appColors.info,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppText.body(
                    'Send a push notification to all registered players in this event.',
                    color: context.appColors.info,
                  ),
                ),
              ],
            ),
          ),
          const VerticalGap.medium(),

          // Title field
          AppText.body('Title', fontWeight: FontWeight.w600),
          const VerticalGap.tiny(),
          TextFormField(
            controller: _titleController,
            decoration: InputDecoration(
              hintText: 'e.g., Important Update',
              filled: true,
              fillColor: context.appColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusButton,
                ),
                borderSide: BorderSide.none,
              ),
            ),
            maxLength: 50,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a title';
              }
              return null;
            },
          ),
          const VerticalGap.small(),

          // Message field
          AppText.body('Message', fontWeight: FontWeight.w600),
          const VerticalGap.tiny(),
          TextFormField(
            controller: _bodyController,
            decoration: InputDecoration(
              hintText: 'e.g., Round 2 starts in 10 minutes!',
              filled: true,
              fillColor: context.appColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusButton,
                ),
                borderSide: BorderSide.none,
              ),
            ),
            maxLines: 3,
            maxLength: 200,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a message';
              }
              return null;
            },
          ),
          const VerticalGap.medium(),

          // Send button
          SizedBox(
            width: double.infinity,
            child: AppButton.primary(
              label: 'Send Notification',
              onPressed: _isSending ? null : _sendMessage,
              icon: Icons.send,
            ),
          ),
          const VerticalGap.small(),
        ],
      ),
    );
  }
}
