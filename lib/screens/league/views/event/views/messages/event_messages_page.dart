import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/event_message.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Page displaying TD messages for the current event.
class EventMessagesPage extends StatefulWidget {
  /// Optional messageId to scroll to and highlight.
  final String? highlightMessageId;

  const EventMessagesPage({super.key, this.highlightMessageId});

  @override
  State<EventMessagesPage> createState() => _EventMessagesPageState();
}

class _EventMessagesPageState extends State<EventMessagesPage> {
  @override
  void initState() {
    super.initState();
    // Mark all messages as read when viewing the page
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LeagueEventProvider>().markAllMessagesAsRead();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppText.heading2('Messages')),
      body: Consumer<LeagueEventProvider>(
        builder: (context, provider, _) {
          final messages = provider.eventMessages;

          if (messages.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.mail_outline,
                    size: 64,
                    color: context.appColors.textMuted,
                  ),
                  const VerticalGap.medium(),
                  AppText.body(
                    'No messages yet',
                    color: context.appColors.textMuted,
                  ),
                  const VerticalGap.small(),
                  AppText.bodySmall(
                    'Messages from the TD will appear here',
                    color: context.appColors.textMuted,
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: messages.length,
            separatorBuilder: (_, __) => const VerticalGap.small(),
            itemBuilder: (context, index) {
              final message = messages[index];
              final bool isHighlighted =
                  message.id == widget.highlightMessageId;

              return _MessageCard(
                message: message,
                isHighlighted: isHighlighted,
              );
            },
          );
        },
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  final EventMessage message;
  final bool isHighlighted;

  const _MessageCard({required this.message, this.isHighlighted = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isHighlighted
            ? context.appColors.secondary.withValues(alpha: 0.1)
            : context.appColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: isHighlighted
            ? Border.all(color: context.appColors.secondary, width: 2)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.campaign,
                size: 20,
                color: context.appColors.secondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppText.body(message.title, fontWeight: FontWeight.bold),
              ),
              AppText.bodySmall(
                message.formattedTime,
                color: context.appColors.textMuted,
              ),
            ],
          ),
          const VerticalGap.small(),
          AppText.body(message.body),
        ],
      ),
    );
  }
}
