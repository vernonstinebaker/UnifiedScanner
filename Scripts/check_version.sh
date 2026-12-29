#!/bin/sh
set -eu

if [ $# -ne 1 ]; then
    echo "Usage: $0 <path-to-UnifiedScanner.app>" >&2
    exit 1
fi

APP_PATH="$1"
if [ -f "$APP_PATH/Contents/Info.plist" ]; then
    PLIST="$APP_PATH/Contents/Info.plist"
elif [ -f "$APP_PATH/Info.plist" ]; then
    PLIST="$APP_PATH/Info.plist"
else
    echo "error: Info.plist not found in $APP_PATH" >&2
    exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DATE=$(git -C "$ROOT" log -1 --format=%cs 2>/dev/null || true)
if [ -n "$DATE" ]; then
    DAY=$(echo "$DATE" | tr -d '-')
    NN=$(git -C "$ROOT" log --format=%cs HEAD | grep -c "^${DATE}$")
    COMMIT=$(git -C "$ROOT" rev-parse --short HEAD)
else
    echo "error: unable to read git commit metadata from $ROOT" >&2
    exit 1
fi

EXPECTED_VERSION=$(echo "$DATE" | awk -F- '{printf "%d.%d.%d", $1, $2, $3}')
EXPECTED_BUILD=$(printf "%s%02d" "$DAY" "$NN")
EXPECTED_COMMIT="$COMMIT"

ACTUAL_VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
ACTUAL_BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")
ACTUAL_COMMIT=$(/usr/libexec/PlistBuddy -c "Print :GitCommit" "$PLIST")

echo "Expected: $EXPECTED_VERSION ($EXPECTED_BUILD, $EXPECTED_COMMIT)"
echo "Actual:   $ACTUAL_VERSION ($ACTUAL_BUILD, $ACTUAL_COMMIT)"

if [ "$ACTUAL_VERSION" != "$EXPECTED_VERSION" ] || [ "$ACTUAL_BUILD" != "$EXPECTED_BUILD" ] || [ "$ACTUAL_COMMIT" != "$EXPECTED_COMMIT" ]; then
    echo "error: version stamp mismatch in $PLIST" >&2
    exit 1
fi
