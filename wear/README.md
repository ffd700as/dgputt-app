# dgputt for Wear OS

Native Kotlin + Jetpack Compose companion app that mirrors the dgputt Apple Watch
app: the free games (StormPutt, Twenty, Fifty, JYLY / JYLY Long, Frøysa, Hundred),
live score mirroring, and offline-safe result delivery back to the phone.

This is a **standalone Gradle project** (not part of the Flutter `android/` build),
so `flutter build` / `flutter run` are completely unaffected. It communicates with
the phone over the Google Wearable Data Layer, speaking the exact protocol the
phone's `watch_connectivity` plugin expects - so **no phone-side changes are
required**.

## Architecture

| Layer                  | Files                                                                       |
| ---------------------- | --------------------------------------------------------------------------- |
| Transport (Data Layer) | `data/WearSession.kt`, `data/Serialization.kt`                              |
| Persistence            | `data/ResultQueue.kt`, `data/RoundPersistence.kt`, `data/UserStateStore.kt` |
| Phone-synced state     | `data/WearUserState.kt`                                                     |
| Game engine            | `games/Game.kt` + one class per game                                        |
| State + navigation     | `GameManager.kt` (ViewModel)                                                |
| UI                     | `ui/*` Compose screens, `ui/theme/DgputtTheme.kt`                           |

### Wire protocol (must match the phone plugin exactly)

- Messages: `MessageClient` path **`watch_connectivity`** (live `scoreUpdate` /
  `roundStarted` / `roundCancelled` / `results`).
- Context: `DataClient` DataItem path **`/watch_connectivity`** (phone → watch
  config/userState/stats/acks; watch → phone results queue).
- Payloads are **Java-serialized `HashMap`s** (`ObjectOutputStream`), using only
  `String` / `Integer` / `Double` / `Boolean` / `ArrayList`. See `Serialization.kt`.
- Results are at-least-once: queued in `ResultQueue`, deduplicated by `roundId` on
  the phone, pruned when the phone acks via `ackedRounds`.

## Build & test

Requires JDK 21 and the Android SDK. `local.properties` points at the SDK.

```bash
cd wear
./gradlew :app:assembleDevDebug      # build dev flavor (applicationId .dev)
./gradlew :app:testDevDebugUnitTest  # run game-logic + serialization unit tests
./gradlew :app:installDevDebug       # install to a connected watch
```

### Flavors - must match the installed phone app

The Data Layer only delivers between apps with the **same applicationId** and the
**same signing certificate**.

| Flavor | applicationId                  | Pair with phone             |
| ------ | ------------------------------ | --------------------------- |
| `dev`  | `com.erlendjohnsen.dgputt.dev` | `flutter run --flavor dev`  |
| `prod` | `com.erlendjohnsen.dgputt`     | `flutter run --flavor prod` |

Debug builds of both the phone app and this app use the shared
`~/.android/debug.keystore`, so their signatures match automatically.

## Running on a physical Galaxy Watch 7 (local dev)

The watch charges wirelessly and has no data USB, so ADB is **wireless only**. The
watch drops wireless debugging when it sleeps (and the port then changes), so put
it on the charger and enable **Developer options → Stay awake** first.

### One-time setup

1. `adb` on PATH (add once): `echo 'export PATH="$HOME/Library/Android/sdk/platform-tools:$PATH"' >> ~/.zshrc && source ~/.zshrc`
2. Watch: enable **Developer options** (Settings → About → Software → tap build
   number ~7×), then turn on **Wireless debugging** and **Stay awake**.
3. Pair once - on the watch: Wireless debugging → **Pair new device** (shows an
   IP:pair-port + code). Then on the Mac:
   ```bash
   adb pair <ip>:<pair-port>      # enter the code shown right now
   ```

### Every session

```bash
# 1. Connect (read the CURRENT ip:connect-port from the watch's Wireless debugging
#    screen - the connect port differs from the pair port and changes on reconnect)
adb connect <ip>:<connect-port>
adb devices                        # note the watch serial

# 2. Build + install + launch the prod-debug app on the watch
cd wear
./scripts/run-on-watch.sh <watch-serial>
```

`run-on-watch.sh` builds `assembleProdDebug`, installs, and launches. If the watch
was already installed from Play first, uninstall it once:
`adb -s <serial> uninstall com.erlendjohnsen.dgputt`.

### To exercise phone↔watch sync (real game content)

The Data Layer only works between apps with the **same signature + applicationId**,
so pair two local debug builds:

- Phone (prod): uninstall the Play build first, then `flutter run --flavor prod -t lib/main_prod.dart`.
- Watch: prod-debug via the script above.

Then: open a game on the phone → the watch receives `config` and offers **Start**;
play a round → the phone mirrors live `scoreUpdate` and saves it via
`ScoreService().saveRound` with `fromWatch: true` (check Firebase `_dgputt2/{uid}`
and the `watch_round_saved` analytics event). Offline test: airplane-mode the phone
mid-round, finish on the watch → the result queues and delivers on reconnect.

### Screenshots (for the Play store listing)

```bash
adb -s <watch-serial> exec-out screencap -p > wear-1.png
```

## Release (ships alongside the phone app)

Unlike iOS (where the watchOS app is embedded in one bundle), a Wear OS app is a
**separate AAB** with the same package name. **Since August 2023 Google Play
requires Wear OS releases to be published on a DEDICATED Wear OS track**, managed
separately from the phone app - the Wear AAB cannot ride in the same release as
the phone AAB. So one fastlane run does **two uploads to two tracks**. Wiring:

- `wear/app/build.gradle.kts` syncs `versionName`/`versionCode` from `pubspec.yaml`
  (versionCode offset by +900000 so it never collides with the phone's), signs
  release builds with the phone's shared upload keystore (`android/key.properties`),
  and declares the `AD_ID` permission (consistency with the app's Play advertising-ID
  declaration).
- `android/fastlane/Fastfile` builds the Wear AAB (`build_wear_aab`), uploads the
  phone AAB to the mobile track and the Wear AAB to the Wear OS track (`upload_wear`).
- `scripts/release.sh` builds the Wear AAB in its Android flows before uploading.

**One-time Play Console setup:**

1. Advanced settings → Form factors → **Wear OS** → create Wear OS track(s).
2. Note each track's API name (in its Console URL); set `WEAR_INTERNAL_TRACK` (and
   optionally `WEAR_PROD_TRACK`, default `wear:production`) as env vars for fastlane.
3. Add the test watch's Google account to the Wear OS testing track - the watch
   pulls the app from its own Play Store.

Then `bundle exec fastlane android internal` (or `./scripts/release.sh android`)
publishes both the phone and Wear releases.

## Not yet implemented (post-MVP)

- Rotary/bezel scrolling is not explicitly wired (touch scrolling works); the
  screens use a simple scroll rather than the paged StatsPages of the watchOS app.
- `WearableListenerService` for a "round ready" notification while the app is closed.
- OngoingActivity for a foreground presence during long rounds.
