#!/usr/bin/env bash
# Build IPA chưa ký trên máy Mac có Xcode. IPA này phải ký lại bằng
# AltStore / SideStore / Feather / eSign mới cài được lên iPhone.
set -euo pipefail
cd "$(dirname "$0")/.."

command -v xcodegen >/dev/null || brew install xcodegen
xcodegen generate

xcodebuild \
  -project EldFolder.xcodeproj \
  -scheme EldFolder \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -archivePath build/EldFolder.xcarchive \
  archive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO

rm -rf Payload EldFolder-unsigned.ipa
mkdir Payload
cp -R build/EldFolder.xcarchive/Products/Applications/EldFolder.app Payload/
zip -r EldFolder-unsigned.ipa Payload
echo "Xong: EldFolder-unsigned.ipa"
