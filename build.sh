#!/bin/bash
set -euo pipefail
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi
xcodegen generate
tmp=$(mktemp -d)
xcodebuild -project FolderX.xcodeproj -scheme FolderX -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$tmp/build" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir -p "$tmp/Payload"
ditto "$tmp/build/Build/Products/Release-iphoneos/FolderX.app" "$tmp/Payload/FolderX.app"
host="$tmp/Payload/FolderX.app"
widget="$host/PlugIns/FolderXWidget.appex"
test -x "$host/FolderX"
test -x "$widget/FolderXWidget"
test "$(plutil -extract NSExtension.NSExtensionPointIdentifier raw "$widget/Info.plist")" = com.apple.widgetkit-extension
test "$(plutil -extract CFBundleIdentifier raw "$widget/Info.plist")" = "$(plutil -extract CFBundleIdentifier raw "$host/Info.plist").widget"
ditto -c -k --keepParent --norsrc "$tmp/Payload" FolderX-unsigned.ipa
unzip -tq FolderX-unsigned.ipa
