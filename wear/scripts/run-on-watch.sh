#!/bin/bash
# Build, install and launch the dgputt Wear OS app (prod-debug) on a connected
# Galaxy Watch (or any Wear OS device).
#
# Usage:
#   ./scripts/run-on-watch.sh [adb-serial]
#
# The serial is required when more than one device is connected (e.g. the phone
# is also attached). Get it from `adb devices`. With exactly one device it is
# auto-selected. Connect the watch first:
#   adb connect <watch-ip>:<connect-port>
set -e

# Run from the wear/ project root regardless of where this is invoked.
cd "$(dirname "$0")/.."

export PATH="$HOME/Library/Android/sdk/platform-tools:$PATH"
export JAVA_HOME="$(/usr/libexec/java_home -v 21)"

APP_ID="com.erlendjohnsen.dgputt"
APK="app/build/outputs/apk/prod/debug/app-prod-debug.apk"

# Resolve the target device serial.
devices="$(adb devices | awk 'NR>1 && $2=="device" {print $1}')"
count="$(printf '%s\n' "$devices" | grep -c .)"

if [ -n "$1" ]; then
  serial="$1"
elif [ "$count" -eq 1 ]; then
  serial="$devices"
else
  echo "Could not pick a device automatically. Connected devices:"
  printf '  %s\n' $devices
  echo "Pass the watch serial explicitly: ./scripts/run-on-watch.sh <serial>"
  exit 1
fi
echo "==> Target device: $serial"

# Safety: the watch app shares the phone app's applicationId, so installing it on
# a phone would replace the real dgputt app. Refuse anything that isn't a watch.
chars="$(adb -s "$serial" shell getprop ro.build.characteristics 2>/dev/null | tr -d '\r')"
case "$chars" in
  *watch*) ;;
  *)
    echo "Refusing: $serial is not a Wear OS device (characteristics: '$chars')."
    echo "Pass the WATCH serial - the ip:port entry from 'adb devices', not the phone."
    exit 1
    ;;
esac

echo "==> Building prod-debug APK..."
./gradlew :app:assembleProdDebug -q

echo "==> Installing..."
adb -s "$serial" install -r "$APK"

echo "==> Launching..."
adb -s "$serial" shell monkey -p "$APP_ID" -c android.intent.category.LAUNCHER 1 >/dev/null

echo "==> Done. App launched on $serial."
