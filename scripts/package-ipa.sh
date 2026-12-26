#!/usr/bin/env bash
# Đóng gói EldFolder.app (đã archive, chưa ký) thành IPA.
# IPA chưa ký, không nhúng entitlements.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_SRC="${1:-build/EldFolder.xcarchive/Products/Applications/EldFolder.app}"
rm -rf Payload EldFolder-unsigned.ipa
mkdir Payload
ditto "$APP_SRC" Payload/EldFolder.app

# KHÔNG ký ad-hoc nhúng entitlements gốc: chứng chỉ sideload có
# profile ghi cứng bundle ID/App Group riêng, giữ entitlements gốc
# sẽ bị iOS từ chối cài. Để tool ký tự inject entitlements của
# profile; app tự nhận App Group được cấp (FolderStore).

# Chép icon đóng gói sẵn vào app + widget (XcodeGen resources
# không chép thư mục này vào archive)
if [ -d Shared/BundledIcons ]; then
  mkdir -p Payload/EldFolder.app/BundledIcons \
           Payload/EldFolder.app/PlugIns/EldFolderWidget.appex/BundledIcons
  cp Shared/BundledIcons/*.png Payload/EldFolder.app/BundledIcons/ 2>/dev/null || true
  cp Shared/BundledIcons/*.png \
     Payload/EldFolder.app/PlugIns/EldFolderWidget.appex/BundledIcons/ 2>/dev/null || true
  echo "Bundled icons: $(ls Payload/EldFolder.app/BundledIcons | wc -l)"
fi

ditto -c -k --keepParent Payload EldFolder-unsigned.ipa
ls -lh EldFolder-unsigned.ipa
