import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/event.dart';
import 'package:dgputt/screens/league/views/event/views/messages/event_messages_page.dart';
import 'package:dgputt/screens/league/views/league/league.dart';
import 'package:dgputt/services/league/league_event_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/utils/navigator_key.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Screen that handles deep linking to leagues and events from push notifications.
///
/// This screen loads the necessary data and navigates to the appropriate screen.
/// It's designed to be shown briefly while loading data before navigating.
class DeepLinkLoaderScreen extends StatefulWidget {
  final String leagueId;
  final String? eventId;
  final bool showMessages;
  final String? highlightMessageId;

  const DeepLinkLoaderScreen({
    super.key,
    required this.leagueId,
    this.eventId,
    this.showMessages = false,
    this.highlightMessageId,
  });

  /// Static navigation method to be called from notification handlers
  static Future<void> navigateToLeagueEvent({
    required String leagueId,
    String? eventId,
    bool showMessages = false,
    String? highlightMessageId,
  }) async {
    await navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => DeepLinkLoaderScreen(
          leagueId: leagueId,
          eventId: eventId,
          showMessages: showMessages,
          highlightMessageId: highlightMessageId,
        ),
      ),
    );
  }

  @override
  State<DeepLinkLoaderScreen> createState() => _DeepLinkLoaderScreenState();
}

class _DeepLinkLoaderScreenState extends State<DeepLinkLoaderScreen> {
  final LeagueEventService _leagueEventService = LeagueEventService();

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAndNavigate();
  }

  Future<void> _loadAndNavigate() async {
    try {
      if (kDebugMode) {
        debugPrint('🔗 DeepLink: Loading league ${widget.leagueId}');
        if (widget.eventId != null) {
          debugPrint('🔗 DeepLink: Loading event ${widget.eventId}');
        }
      }

      // 1. Fetch league data from Firebase
      final leagueSnapshot = await FirebaseDatabase.instance
          .ref('_leagues')
          .child(widget.leagueId)
          .get();

      if (!leagueSnapshot.exists) {
        throw Exception('League not found');
      }

      final leagueData = Map<String, dynamic>.from(leagueSnapshot.value as Map);
      leagueData['id'] = widget.leagueId;
      final league = LeagueInstance.fromJson(leagueData);

      if (!mounted) return;

      // 2. Set active league via provider
      final activeLeagueProvider = context.read<ActiveLeagueProvider>();
      await activeLeagueProvider.setActiveLeague(league);

      // 3. If eventId is provided, navigate to the event
      if (widget.eventId != null && widget.eventId!.isNotEmpty) {
        // Fetch and set active event
        final event = await _leagueEventService.getEvent(
          widget.leagueId,
          widget.eventId!,
        );

        if (event != null && mounted) {
          final eventProvider = context.read<LeagueEventProvider>();
          await eventProvider.setActiveEvent(
            event,
            activeLeagueProvider.leagueRef!,
            context,
          );

          if (kDebugMode) {
            debugPrint('🔗 DeepLink: Navigating to event ${widget.eventId}');
          }

          if (!mounted) return;

          // Replace this screen with League, then push NewEvent
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const League()),
          );
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NewEvent()),
          );

          // If this is from an admin_message notification, open messages page
          if (widget.showMessages) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => EventMessagesPage(
                  highlightMessageId: widget.highlightMessageId,
                ),
              ),
            );
          }
        } else {
          // Event not found, just go to league
          if (kDebugMode) {
            debugPrint('🔗 DeepLink: Event not found, navigating to league');
          }
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const League()),
          );
        }
      } else {
        // No eventId, just navigate to league
        if (kDebugMode) {
          debugPrint('🔗 DeepLink: Navigating to league ${widget.leagueId}');
        }
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const League()),
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 DeepLink error: $e');
      }
      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not load content. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: context.appColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: _isLoading
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator.adaptive(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      context.appColors.primary,
                    ),
                  ),
                  const VerticalGap.medium(),
                  AppText.body('Loading...'),
                ],
              )
            : Padding(
                padding: context.appDimensions.paddingPage,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 48,
                      color: context.appColors.error,
                    ),
                    const VerticalGap.medium(),
                    AppText.body(
                      _errorMessage ?? 'An error occurred',
                      textAlign: TextAlign.center,
                    ),
                    const VerticalGap.large(),
                    AppButton.text(
                      label: 'Go Back',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
