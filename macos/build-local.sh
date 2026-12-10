#!/usr/bin/env bash
# Builds the macOS app + widget extension with only the Command Line Tools installed
# (no Xcode/xcodebuild needed). The GitHub workflow uses XcodeGen + xcodebuild instead.
#
# NOTE: This is a development preview build. WidgetKit also expects the AppIntents
# metadata that Xcode's build step generates, so a widget installed from this bundle
# may fail to load. Use the Xcode/CI build for an installable widget.
#
#   ./build-local.sh            -> build/local/AzanWidgetMac.app
#   ./build-local.sh --install  -> also copies it to /Applications
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="AzanWidgetMac"
BUNDLE_ID="ir.azanwidget.mac"
WIDGET_BUNDLE_ID="ir.azanwidget.mac.widget"
SDK="$(xcrun --show-sdk-path)"
TARGET="$(uname -m)-apple-macos14.0"
OUT="build/local"
APP="$OUT/$APP_NAME.app"
APPEX="$APP/Contents/PlugIns/AzanWidgetWidget.appex"

rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" \
         "$APPEX/Contents/MacOS" "$APPEX/Contents/Resources"

SHARED=(Shared/*.swift)
COMMON=(-parse-as-library -O -target "$TARGET" -sdk "$SDK")

echo "Compiling $APP_NAME"
swiftc "${COMMON[@]}" App/*.swift Widget/Config.swift "${SHARED[@]}" \
  -o "$APP/Contents/MacOS/$APP_NAME" \
  -framework SwiftUI -framework AppKit -framework CoreLocation

echo "Compiling AzanWidgetWidget"
swiftc "${COMMON[@]}" Widget/*.swift "${SHARED[@]}" \
  -o "$APPEX/Contents/MacOS/AzanWidgetWidget" \
  -framework SwiftUI -framework WidgetKit -framework AppIntents -framework CoreLocation

for dest in "$APP/Contents/Resources" "$APPEX/Contents/Resources"; do
  mkdir -p "$dest/Fonts"
  cp Fonts/*.ttf "$dest/Fonts"/
  cp Icon/AppIcon.icns "$dest"/
  mkdir -p "$dest/Tables"
  if compgen -G "Tables/*.txt" > /dev/null; then
    cp Tables/*.txt "$dest/Tables"/
  else
    echo "warning: no prayer tables in Tables/ — run tools/fetch_tables.py Tables" >&2
  fi
done

fill_plist() {
  local plist="$1" executable="$2" identifier="$3"
  sed -i '' \
    -e "s/\$(EXECUTABLE_NAME)/$executable/g" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$identifier/g" \
    -e "s/\$(MARKETING_VERSION)/1.0/g" \
    -e "s/\$(CURRENT_PROJECT_VERSION)/$(git rev-list --count HEAD 2>/dev/null || echo 1)/g" \
    "$plist"

  # Keys Xcode normally injects while processing Info.plist.
  local sdkver
  sdkver="$(xcrun --show-sdk-version)"
  plutil -replace CFBundleSupportedPlatforms -json '["MacOSX"]' "$plist" 2>/dev/null \
    || plutil -insert CFBundleSupportedPlatforms -json '["MacOSX"]' "$plist"
  plutil -replace DTPlatformName -string macosx "$plist" 2>/dev/null \
    || plutil -insert DTPlatformName -string macosx "$plist"
  plutil -replace DTSDKName -string "macosx$sdkver" "$plist" 2>/dev/null \
    || plutil -insert DTSDKName -string "macosx$sdkver" "$plist"
}

cp App/Info.plist "$APP/Contents/Info.plist"
fill_plist "$APP/Contents/Info.plist" "$APP_NAME" "$BUNDLE_ID"
cp Widget/Info.plist "$APPEX/Contents/Info.plist"
fill_plist "$APPEX/Contents/Info.plist" "AzanWidgetWidget" "$WIDGET_BUNDLE_ID"

echo "Signing (ad-hoc)"
codesign --force --sign - --timestamp=none --entitlements Widget/AzanWidgetWidget.entitlements "$APPEX"
codesign --force --sign - --timestamp=none --entitlements App/AzanWidgetMac.entitlements "$APP"

echo "Built $APP"
if [[ "${1:-}" == "--install" ]]; then
  rm -rf "/Applications/$APP_NAME.app"
  cp -R "$APP" "/Applications/$APP_NAME.app"
  echo "Installed /Applications/$APP_NAME.app"
fi
