#!/bin/bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <app-bundle> <signing-identity>" >&2
    exit 2
fi

APP_BUNDLE="$1"
SIGNING_IDENTITY="$2"
ENTITLEMENTS="Reframed/Reframed.entitlements"

if [ ! -d "$APP_BUNDLE" ]; then
    echo "App bundle not found: $APP_BUNDLE" >&2
    exit 1
fi

FRAMEWORKS="$APP_BUNDLE/Contents/Frameworks"
if [ -d "$FRAMEWORKS" ]; then
    while IFS= read -r -d '' binary; do
        codesign --force --options runtime --sign "$SIGNING_IDENTITY" "$binary"
    done < <(find "$FRAMEWORKS" -type f -perm -111 -print0)

    while IFS= read -r -d '' code; do
        codesign --force --options runtime --sign "$SIGNING_IDENTITY" "$code"
    done < <(find "$FRAMEWORKS" -depth \( -name '*.framework' -o -name '*.app' -o -name '*.xpc' -o -name '*.appex' \) -print0)
fi

codesign --force --options runtime --entitlements "$ENTITLEMENTS" --sign "$SIGNING_IDENTITY" "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

team_id() {
    local details
    details=$(codesign -dv --verbose=2 "$1" 2>&1) || return 1
    printf '%s\n' "$details" | sed -n 's/^TeamIdentifier=//p' | head -n 1 | grep -v '^not set$' || true
}

APP_TEAM="$(team_id "$APP_BUNDLE")"
while IFS= read -r -d '' code; do
    CODE_TEAM="$(team_id "$code")"
    if [ "$APP_TEAM" != "$CODE_TEAM" ]; then
        echo "Team ID mismatch: $code" >&2
        exit 1
    fi
done < <(find "$APP_BUNDLE/Contents" -depth \( -name '*.framework' -o -name '*.app' -o -name '*.xpc' -o -name '*.appex' \) -print0)

echo "Signed and verified $APP_BUNDLE with identity $SIGNING_IDENTITY"
