#!/bin/bash
set -euo pipefail

rm -rf build/
mkdir -p build

echo "Build Started!"
echo

/bin/bash scripts/build_uvc_libs.sh

XCODEBUILD_LOG="$PWD/build/xcodebuild.log"
dump_build_errors() {
  rc=$?
  if [ $rc -ne 0 ] && [ -f "$XCODEBUILD_LOG" ]; then
    echo "=== xcodebuild errors ==="
    grep -nE "error:|fatal error|note:" "$XCODEBUILD_LOG" | tail -60 || true
    echo "=== xcodebuild log tail ==="
    tail -100 "$XCODEBUILD_LOG" || true
  fi
}
trap dump_build_errors EXIT
XCODEBUILD_CMD=(
  xcodebuild
  -project lara.xcodeproj
  -scheme lara
  -configuration Debug
  -sdk iphoneos
  -arch arm64e
  CODE_SIGNING_ALLOWED=NO
  CODE_SIGNING_REQUIRED=NO
  CODE_SIGN_IDENTITY=""
  CODE_SIGN_ENTITLEMENTS="Config/lara.entitlements"
  archive
  -archivePath "$PWD/build/lara.xcarchive"
)
if command -v xcpretty >/dev/null 2>&1; then
  "${XCODEBUILD_CMD[@]}" 2>&1 | tee "$XCODEBUILD_LOG" | xcpretty
else
  "${XCODEBUILD_CMD[@]}" 2>&1 | tee "$XCODEBUILD_LOG"
fi

APP_PATH="$PWD/build/lara.xcarchive/Products/Applications/lara.app"
if [ ! -d "$APP_PATH" ]; then
  echo "Missing app at $APP_PATH"
  exit 1
fi
rm -rf "$PWD/build/Payload"
mkdir -p "$PWD/build/Payload"
cp -R "$APP_PATH" "$PWD/build/Payload/"

plutil -replace UIFileSharingEnabled -bool YES "$PWD/build/Payload/lara.app/Info.plist"

if command -v ldid >/dev/null 2>&1; then
  ldid -SConfig/lara.entitlements "$PWD/build/Payload/lara.app/lara"
else
  echo "ldid not installed; falling back to codesign ad-hoc with entitlements"
  /usr/bin/codesign --force --sign - --entitlements Config/lara.entitlements "$PWD/build/Payload/lara.app/lara"
fi
(cd "$PWD/build" && /usr/bin/zip -qry lara.ipa Payload)
unzip -t "$PWD/build/lara.ipa" >/dev/null

echo
echo "build successful!"
echo "ipa at: build/lara.ipa"
exit 0
