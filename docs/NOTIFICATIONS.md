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
│  • FID registration (register/onRegistered/unregister)      │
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

| Component                     | Location                        | Responsibility                    |
| ----------------------------- | ------------------------------- | --------------------------------- |
| `NotificationService`         | `lib/notifications/services/`   | FCM integration, permissions, FID |
| `PushRegistrationStore`       | `lib/notifications/services/`   | Local FID save time, legacy token |
| `NotificationPayload`         | `lib/notifications/models/`     | Type-safe notification data model |
| `NotificationParser`          | `lib/notifications/models/`     | Parse RemoteMessage to payload    |
| `NotificationHandler`         | `lib/notifications/handlers/`   | Abstract handler interface        |
| `NotificationRegistry`        | `lib/notifications/handlers/`   | Handler registration & lookup     |
| `NotificationDispatcher`      | `lib/notifications/handlers/`   | Route payload to correct handler  |
| `NotificationTokenRepository` | `lib/notifications/repository/` | FID persistence interface         |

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

### Device registration (FID)

The app registers with FCM by **Firebase Installation ID (FID)**, not by
registration token. This is switched on natively, and it turns off
`getToken()` / `deleteToken()` on both platforms:

- Android: `<meta-data android:name="firebase_messaging_installation_id_enabled" android:value="true" />` in `android/app/src/main/AndroidManifest.xml`
- iOS: `FirebaseMessagingInstallationIdEnabled = YES` in `ios/Runner/Info.plist`

Lifecycle (`NotificationService`):

| When                           | What happens                                                                                                                                                                                                                            |
| ------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| App start / login (`Root`)     | `setUserId(uid)`, `requestPermission()`, then `register()`. FCM reports the FID on `onRegistered`, and the FID is saved for the user unless it was saved for the same user in the last 7 days (local timestamp in `SharedPreferences`). |
| FID saved                      | If a legacy registration token for this device is known locally, its docs are deleted from both collections. If not, the backend prunes it when FCM answers `UNREGISTERED`.                                                             |
| Logout (`AuthService.signOut`) | Before `FirebaseAuth.signOut()`: the FID docs are deleted from both collections, `unregister()` is called, and the local "saved" timestamp is cleared so the next login saves again.                                                    |

The legacy token: older app versions never stored their token locally, and
with FID registration on FCM refuses `getToken()`. The app tries once per
install (5 s timeout) and keeps the token if it gets one; normally it does not,
and the old token doc is removed by `functions/helpers/push.js` the first time
a send to it fails with `UNREGISTERED`.

### Storage Structure (Firestore)

Written by the app, read by `functions/helpers/push.js`:

```
/fcm_tokens/{fid}
  ├── type: "fid"
  ├── fid: string
  ├── userId: string
  ├── platform: "ios" | "android"
  ├── createdAt: timestamp
  └── updatedAt: timestamp

/users/{userId}/fcm_tokens/{fid}
  └── (same fields)
```

Legacy docs from older app versions (doc id = token, no `type`):

```
/users/{userId}/fcm_tokens/{token}
  ├── token: string
  ├── userId: string
  ├── platform: "ios" | "android"
  ├── createdAt: timestamp
  └── updatedAt: timestamp
```

Both kinds live side by side until every user is on an FID app. `push.js`
takes the kind only from `type`: `fid` → `send({ fid })`, otherwise
`send({ token })`. Never guess the kind from the id.

### Sending Notifications

Every function that notifies a user goes through `functions/helpers/push.js`:

```javascript
const { getPushTargetsForUsers, sendToTargets } = require("./push");

const targets = await getPushTargetsForUsers(userIds); // FIDs and legacy tokens
const results = await sendToTargets(targets, {
  data: { type: "league_update", entityId: leagueId, title, body },
  notification: { title, body },
  android: { priority: "high", notification: { channelId: "dgputt_default" } },
  apns: { payload: { aps: { sound: "default", badge: 1 } } },
});
```

`sendToTargets` addresses each message with `fid` or `token` and deletes a
target from both collections when FCM says it is dead
(`registration-token-not-registered`, `invalid-registration-token`,
`installation-id-not-registered`). Do not read `fcm_tokens` and call
`admin.messaging()` directly.

---

## Testing Guide

### Smoke Test Checklist

- [ ] **Foreground notification display**: App is open, notification appears as local notification
- [ ] **Background tap navigation**: App in background, tap notification, correct screen opens
- [ ] **Cold start (initialMessage)**: App killed, tap notification, app opens to correct screen
- [ ] **FID registration**: Fresh install + login writes `type: "fid"` docs in both collections
- [ ] **Logout**: FID docs are deleted and the device gets no more pushes
- [ ] **Permission denied**: Verify graceful handling when user denies permission

### Testing with Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com) → Cloud Messaging
2. Click "Send your first message"
3. Enter title and body
4. Click "Send test message"
5. Enter the device's FID (visible in debug logs). If the console only takes registration tokens, test through a function instead (for example by creating a league event).
6. Click "Test"

**Note**: Console messages use notification payload, not data. For full testing, use the curl method below.

### Testing with the HTTP v1 API

The legacy `fcm/send` endpoint is gone. Send to an FID with the v1 API and an
OAuth token from a service account that can send messages:

```bash
curl -X POST \
  -H "Authorization: Bearer $(gcloud auth print-access-token)" \
  -H "Content-Type: application/json" \
  -d '{
    "message": {
      "fid": "DEVICE_FID",
      "notification": { "title": "Test", "body": "This is a test" },
      "data": { "type": "league_update", "entityId": "test_league_123" }
    }
  }' \
  https://fcm.googleapis.com/v1/projects/PROJECT_ID/messages:send
```

### Emulator Limitations

| Platform         | Limitation                        | Workaround                   |
| ---------------- | --------------------------------- | ---------------------------- |
| iOS Simulator    | Cannot receive push notifications | Use physical device          |
| Android Emulator | Works with Google Play Services   | Use emulator with Play Store |

### Getting the FID for Testing

The FID is logged in debug mode when FCM reports it:

```
📬 NotificationService: Registered FID: cXXXXXXX...
```

Or access programmatically:

```dart
final fid = NotificationService.instance.fid;
```

---

## Troubleshooting

### iOS Issues

| Issue                  | Cause                          | Solution                                                       |
| ---------------------- | ------------------------------ | -------------------------------------------------------------- |
| No permission prompt   | Already denied or provisional  | Reset in Settings → dgputt → Notifications                     |
| No FID / no pushes     | APNs not configured            | Upload APNs key to Firebase Console                            |
| `register()` fails     | FID flag missing in Info.plist | Add `FirebaseMessagingInstallationIdEnabled = YES`             |
| Background not working | Background Modes missing       | Xcode → Capabilities → Background Modes → Remote notifications |
| Production not working | Wrong APS environment          | Check entitlements: `production` for release                   |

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

**`register()` / `unregister()` fail on Android**

- The `firebase_messaging_installation_id_enabled` meta-data is missing from `AndroidManifest.xml`

**`getToken()` / `deleteToken()` fail**

- Expected: they are turned off once FID registration is on. Use `register()` / `unregister()`

**Dead FID or token**

- `functions/helpers/push.js` deletes it from both collections on the next send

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
│   ├── notification_service.dart # Main FCM service
│   └── push_registration_store.dart # Local FID save time, legacy token
└── repository/
    ├── repository.dart          # Export barrel
    ├── notification_token_repository.dart # Interface
    └── firestore_token_repository.dart    # Firestore impl
```

---

## Version History

| Version | Date       | Changes                                     |
| ------- | ---------- | ------------------------------------------- |
| 1.0.0   | 2026-02-14 | Initial implementation                      |
| 2.0.0   | 2026-12-18 | Register by FID; legacy tokens only deleted |
