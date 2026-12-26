#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT="$SCRIPT_DIR/ZigmaFree.xcodeproj"
DERIVED_DATA="$SCRIPT_DIR/build/DerivedData"
DIST="$SCRIPT_DIR/dist"
APP="$DERIVED_DATA/Build/Products/Release-iphoneos/ZigmaFree.app"
STAGING="$SCRIPT_DIR/build/ipa-staging"
IPA="$DIST/ZigmaFree-unsigned.ipa"

xcodebuild \
  -project "$PROJECT" \
  -scheme ZigmaFree \
  -sdk iphoneos \
  -configuration Release \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY= \
  build

test -d "$APP"
rm -rf "$STAGING" "$IPA"
mkdir -p "$STAGING/Payload" "$DIST"
ditto "$APP" "$STAGING/Payload/ZigmaFree.app"

if [ -e "$STAGING/Payload/ZigmaFree.app/embedded.mobileprovision" ]; then
  echo "Unexpected provisioning profile in unsigned app bundle." >&2
  exit 1
fi

(cd "$STAGING" && /usr/bin/zip -qr "$IPA" Payload)
/usr/bin/unzip -tq "$IPA"
echo "Created $IPA"
