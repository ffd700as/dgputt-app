# Push Notifications System

This document describes the push notification architecture for dgputt, including payload format, backend integration, and testing procedures.

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Payload Contract](#payload-contract)
3. [Adding New Notification Types](#adding-new-notification-types)
4. [Backend Integration](#backend-integration)
5. [Testing Guide](#testing-guide)
6. [Troubleshooting](#troubleshooting)

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                     FCM (Firebase Cloud Messaging)          │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   NotificationService                        │
│  • Permission flow (iOS/Android 13+)                        │
│  • Token management (get/refresh)                           │
│  • Foreground display (local notifications)                 │
│  • Background handler setup                                 │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   NotificationParser                         │
│  • RemoteMessage → NotificationPayload                      │
│  • Validation & fallbacks                                   │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   NotificationDispatcher                     │
│  • Find matching handler from registry                      │
│  • Execute handler with context                             │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   NotificationRegistry                       │
│  ┌─────────────────┐ ┌─────────────────┐ ┌───────────────┐ │
│  │ LeagueHandler   │ │ DeepLinkHandler │ │ GenericHandler│ │
│  │ (priority: 50)  │ │ (priority: 10)  │ │ (priority:-100)│ │
│  └─────────────────┘ └─────────────────┘ └───────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

### Key Components

| Component                     | Location                        | Responsibility                       |
| ----------------------------- | ------------------------------- | ------------------------------------ |
| `NotificationService`         | `lib/notifications/services/`   | FCM integration, permissions, tokens |
| `NotificationPayload`         | `lib/notifications/models/`     | Type-safe notification data model    |
| `NotificationParser`          | `lib/notifications/models/`     | Parse RemoteMessage to payload       |
| `NotificationHandler`         | `lib/notifications/handlers/`   | Abstract handler interface           |
| `NotificationRegistry`        | `lib/notifications/handlers/`   | Handler registration & lookup        |
| `NotificationDispatcher`      | `lib/notifications/handlers/`   | Route payload to correct handler     |
| `NotificationTokenRepository` | `lib/notifications/repository/` | Token persistence interface          |

---

## Payload Contract

All notifications should use the **data payload** for consistency. The notification field can be used for display, but logic should rely on data.

### Standard Fields

| Field      | Type   | Required | Description                                |
| ---------- | ------ | -------- | ------------------------------------------ |
| `type`     | string | **Yes**  | Notification type (see enum values below)  |
| `entityId` | string | No       | ID of related entity (league, round, user) |
| `route`    | string | No       | Deep link path for navigation              |
| `title`    | string | No       | Notification title                         |
| `body`     | string | No       | Notification body text                     |
| `metadata` | object | No       | Additional type-specific data              |

### Notification Types

```
generic        - Default/fallback type
deep_link      - Generic navigation to a route
league_update  - League events, updates, invitations
round_update   - Round/game related notifications
friend_activity - Friend activity notifications
achievement    - Milestones and achievements
promo          - Marketing/promotional
system         - Maintenance, updates
```

### Example Payloads

#### League Update

```json
{
  "data": {
    "type": "league_update",
    "entityId": "league_abc123",
    "title": "New League Event",
    "body": "Tournament this Saturday at 10am",
    "metadata": {
      "eventId": "event_xyz789",
      "action": "event_created",
      "eventDate": "2026-03-01T10:00:00Z"
    }
  }
}
```

#### Deep Link

```json
{
  "data": {
    "type": "deep_link",
    "route": "/profile/stats",
    "title": "Check your stats",
    "body": "You've improved 15% this week!"
  }
}
```

#### Generic with Display

```json
{
  "notification": {
    "title": "Welcome to dgputt!",
    "body": "Start tracking your putts today"
  },
  "data": {
    "type": "generic"
  }
}
```

---

## Adding New Notification Types

### Step 1: Add Type to Enum

```dart
// lib/notifications/models/notification_type.dart
enum NotificationType {
  // ... existing types ...

  /// My new notification type
  myNewType('my_new_type'),
}
```

### Step 2: Create Handler

```dart
// lib/notifications/handlers/my_new_handler.dart
import '../models/models.dart';
import 'notification_handler.dart';

class MyNewHandler implements NotificationHandler {
  @override
  String get handlerId => 'my_new_handler';

  @override
  int get priority => 50; // Higher = checked first

  @override
  bool canHandle(NotificationPayload payload) {
    return payload.type == NotificationType.myNewType;
  }

  @override
  Future<NotificationHandleResult> handle(
    NotificationPayload payload,
    NotificationContext context,
  ) async {
    if (!context.isFromTap) {
      // Not a tap - just acknowledge
      return NotificationHandleResult.handled;
    }

    // Handle tap - navigate, update state, etc.
    final entityId = payload.entityId;
    if (entityId != null) {
      Get.to(() => MyScreen(id: entityId));
    }

    return NotificationHandleResult.handled;
  }
}
```

### Step 3: Register Handler

```dart
// In your app initialization or NotificationService
NotificationRegistry.instance.register(MyNewHandler());
```

### Step 4: Export (optional)

```dart
// lib/notifications/handlers/handlers.dart
export 'my_new_handler.dart';
```

---

## Backend Integration

### Token Storage Structure (Firestore)

```
/fcm_tokens/{token}
  ├── token: string
  ├── userId: string?
  ├── platform: "ios" | "android"
  ├── createdAt: timestamp
  └── updatedAt: timestamp

/users/{userId}/fcm_tokens/{token}
  └── (same structure for user-specific queries)
```

### Sending Notifications (Firebase Admin SDK - Node.js)

```javascript
const admin = require("firebase-admin");

// Send to specific token
async function sendToToken(token, payload) {
  await admin.messaging().send({
    token: token,
    data: {
      type: payload.type,
      entityId: payload.entityId,
      title: payload.title,
      body: payload.body,
      ...payload.metadata,
    },
    // Optional: notification for system tray display
    notification: {
      title: payload.title,
      body: payload.body,
    },
    // Platform-specific options
    android: {
      priority: "high",
      notification: {
        channelId: "dgputt_default",
      },
    },
    apns: {
      payload: {
        aps: {
          sound: "default",
          badge: 1,
        },
      },
    },
  });
}

// Send to user (all their devices)
async function sendToUser(userId, payload) {
  const tokensSnapshot = await admin
    .firestore()
    .collection("users")
    .doc(userId)
    .collection("fcm_tokens")
    .get();

  const tokens = tokensSnapshot.docs.map((doc) => doc.data().token);

  if (tokens.length === 0) return;

  await admin.messaging().sendEachForMulticast({
    tokens: tokens,
    data: payload,
  });
}
```

### Cloud Function Example

```javascript
// functions/index.js
exports.onLeagueEventCreated = functions.firestore
  .document("leagues/{leagueId}/events/{eventId}")
  .onCreate(async (snap, context) => {
    const event = snap.data();
    const leagueId = context.params.leagueId;

    // Get league members
    const membersSnapshot = await admin
      .firestore()
      .collection("leagues")
      .doc(leagueId)
      .collection("members")
      .get();

    // Send to each member
    for (const member of membersSnapshot.docs) {
      await sendToUser(member.id, {
        type: "league_update",
        entityId: leagueId,
        title: "New Event",
        body: event.name,
        eventId: context.params.eventId,
        action: "event_created",
      });
    }
  });
```

---

## Testing Guide

### Smoke Test Checklist

- [ ] **Foreground notification display**: App is open, notification appears as local notification
- [ ] **Background tap navigation**: App in background, tap notification, correct screen opens
- [ ] **Cold start (initialMessage)**: App killed, tap notification, app opens to correct screen
- [ ] **Token refresh**: Delete app data, token is re-registered
- [ ] **Permission denied**: Verify graceful handling when user denies permission

### Testing with Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com) → Cloud Messaging
2. Click "Send your first message"
3. Enter title and body
4. Click "Send test message"
5. Enter your FCM token (visible in debug logs)
6. Click "Test"

**Note**: Console messages use notification payload, not data. For full testing, use the curl method below.

### Testing with curl (Data-only message)

```bash
# Get your server key from Firebase Console → Project Settings → Cloud Messaging

curl -X POST \
  -H "Authorization: key=YOUR_SERVER_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "to": "DEVICE_FCM_TOKEN",
    "data": {
      "type": "league_update",
      "entityId": "test_league_123",
      "title": "Test Notification",
      "body": "This is a test",
      "eventId": "test_event"
    }
  }' \
  https://fcm.googleapis.com/fcm/send
```

### Emulator Limitations

| Platform         | Limitation                        | Workaround                   |
| ---------------- | --------------------------------- | ---------------------------- |
| iOS Simulator    | Cannot receive push notifications | Use physical device          |
| Android Emulator | Works with Google Play Services   | Use emulator with Play Store |

### Getting FCM Token for Testing

The token is logged on app startup in debug mode:

```
📬 Notifications initialized for user: xxx
   Token: dXXXXXXX...
```

Or access programmatically:

```dart
final token = NotificationService.instance.fcmToken;
print('FCM Token: $token');
```

---

## Troubleshooting

### iOS Issues

| Issue                  | Cause                         | Solution                                                       |
| ---------------------- | ----------------------------- | -------------------------------------------------------------- |
| No permission prompt   | Already denied or provisional | Reset in Settings → dgputt → Notifications                     |
| Token is null          | APNs not configured           | Upload APNs key to Firebase Console                            |
| Background not working | Background Modes missing      | Xcode → Capabilities → Background Modes → Remote notifications |
| Production not working | Wrong APS environment         | Check entitlements: `production` for release                   |

**APNs Setup Checklist:**

1. Apple Developer → Identifiers → Your App ID → Push Notifications enabled
2. Create APNs Key (Keys → + → Apple Push Notifications service)
3. Upload to Firebase Console → Project Settings → Cloud Messaging → iOS

### Android Issues

| Issue                              | Cause                         | Solution                                      |
| ---------------------------------- | ----------------------------- | --------------------------------------------- |
| No permission prompt (Android 13+) | Permission not requested      | `requestPermission()` is called in Root       |
| Notification not showing           | Channel importance too low    | Use Importance.high or max                    |
| Notification sound missing         | Channel created without sound | Delete app, reinstall (channels are cached)   |
| Background handler crash           | Not top-level function        | Ensure `@pragma('vm:entry-point')` annotation |

**Android 13+ Permission:**

```xml
<!-- AndroidManifest.xml - automatically added by flutter_local_notifications -->
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
```

### Common Errors

**"MissingPluginException"**

```bash
flutter clean
flutter pub get
cd ios && pod install
```

**"No Firebase App"**

```dart
// Ensure Firebase.initializeApp() is called before notification service
await Firebase.initializeApp();
await NotificationService.instance.initialize();
```

**"Invalid registration token"**

- Token may have expired - call `getToken(forceRefresh: true)`
- User may have uninstalled - implement token cleanup

---

## File Structure

```
lib/notifications/
├── notifications.dart           # Main export file
├── models/
│   ├── models.dart              # Export barrel
│   ├── notification_type.dart   # NotificationType enum
│   ├── notification_payload.dart # NotificationPayload model
│   └── notification_parser.dart  # Parser for RemoteMessage
├── handlers/
│   ├── handlers.dart            # Export barrel
│   ├── notification_handler.dart # Abstract handler interface
│   ├── notification_registry.dart # Handler registration
│   ├── notification_dispatcher.dart # Routing logic
│   ├── generic_notification_handler.dart
│   ├── deep_link_notification_handler.dart
│   └── league_notification_handler.dart
├── services/
│   ├── services.dart            # Export barrel
│   └── notification_service.dart # Main FCM service
└── repository/
    ├── repository.dart          # Export barrel
    ├── notification_token_repository.dart # Interface
    └── firestore_token_repository.dart    # Firestore impl
```

---

## Version History

| Version | Date       | Changes                |
| ------- | ---------- | ---------------------- |
| 1.0.0   | 2026-02-14 | Initial implementation |
