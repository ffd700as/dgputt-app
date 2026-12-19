import 'package:dgputt/api/purchase_api.dart';
import 'package:dgputt/providers/environment_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/screens/auth/auth_screen.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/notifications/notifications.dart';

class Root extends StatefulWidget {
  const Root({super.key});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  bool _pendingNotificationHandled = false;

  dynamic readyRevenueCat() async {
    await PurchaseApi.init();

    if (!mounted) return;

    await Provider.of<RevenueCatProvider>(
      context,
      listen: false,
    ).updatePurchaserStatus();
  }

  /// Initialize push notifications for authenticated user
  Future<void> _initNotifications(String userId) async {
    try {
      // Update user ID for token association
      await NotificationService.instance.setUserId(userId);

      // Request permission (shows system dialog if not yet granted)
      final granted = await NotificationService.instance.requestPermission();

      if (granted) {
        // Register with FCM; the FID is saved when FCM reports it
        await NotificationService.instance.register();
      }

      if (kDebugMode) {
        debugPrint('📬 Notifications initialized for user: $userId');
        debugPrint('   Permission granted: $granted');
        debugPrint('   FID: ${NotificationService.instance.fid}');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 Error initializing notifications: $e');
      }
    }
  }

  /// Handle any pending notification from cold start tap
  Future<void> _handlePendingNotification() async {
    // Small delay to ensure navigation context is fully ready
    await Future.delayed(const Duration(milliseconds: 300));
    await NotificationService.instance.handlePendingNotification();
  }

  @override
  Widget build(BuildContext context) {
    EnvironmentProvider environmentProvider = Provider.of<EnvironmentProvider>(
      context,
    );
    if (kDebugMode) {
      print('${environmentProvider.currentEnv}');
    }
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      if (kDebugMode) {
        print('Firebase User ${currentUser.displayName} was found');
      }
      return FutureBuilder(
        future: Future.wait<void>([
          readyRevenueCat(),
          _initNotifications(currentUser.uid),
        ]),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator.adaptive()),
            );
          }
          // Handle any pending notification from cold start
          // Use post-frame callback to ensure navigation is ready
          if (NotificationService.instance.hasPendingNotification &&
              !_pendingNotificationHandled) {
            _pendingNotificationHandled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _handlePendingNotification();
            });
          }
          return const Home(btmNavBarIndex: 2);
        },
      );
    }
    if (currentUser == null) {
      if (kDebugMode) {
        print('No Firebase User was found');
      }
      return const AuthScreen();
    }

    return Scaffold(
      backgroundColor: context.appColors.background,
      body: const Center(child: CircularProgressIndicator.adaptive()),
    );
  }
}
