#!/bin/bash
set -euo pipefail
xcodebuild -version
checkdir=$(mktemp -d)
xcrun --sdk macosx swiftc Shared/Routes.swift scripts/verify.swift -o "$checkdir/check"
"$checkdir/check"
xcrun --sdk iphoneos --show-sdk-version
if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi
python3 scripts/generate-icon.py
python3 scripts/fetch-icons.py
sips -Z 256 EldFolder/Assets.xcassets/AppIcon.appiconset/icon-1024.png --out build-artwork/local.folderx.direct.png
xcodegen generate
tmp=$(mktemp -d)
xcodebuild -project EldFolder.xcodeproj -scheme EldFolder -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$tmp/build" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir -p "$tmp/Payload"
ditto "$tmp/build/Build/Products/Release-iphoneos/EldFolder.app" "$tmp/Payload/EldFolder.app"
host="$tmp/Payload/EldFolder.app"
widget="$host/PlugIns/EldFolderWidget.appex"
for bundle in "$host" "$widget"; do
  mkdir -p "$bundle/BundledIcons"
  cp build-artwork/* "$bundle/BundledIcons/"
  for id in com.facebook.Facebook com.facebook.Messenger com.burbn.instagram; do
    test -s "$bundle/BundledIcons/$id.jpg" || test -s "$bundle/BundledIcons/$id.png"
  done
done
test -x "$host/EldFolder"
test -x "$widget/EldFolderWidget"
test "$(plutil -extract NSExtension.NSExtensionPointIdentifier raw "$widget/Info.plist")" = com.apple.widgetkit-extension
test "$(plutil -extract CFBundleIdentifier raw "$widget/Info.plist")" = "$(plutil -extract CFBundleIdentifier raw "$host/Info.plist").widget"
ditto -c -k --keepParent --norsrc "$tmp/Payload" FolderX-unsigned.ipa
unzip -tq FolderX-unsigned.ipa
