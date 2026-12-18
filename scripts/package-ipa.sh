#!/usr/bin/env bash
# Đóng gói EldFolder.app (đã archive, chưa ký) thành IPA.
# Ký ad-hoc kèm entitlements để App Group được nhúng vào binary —
# tool ký lại (Feather/eSign) giữ entitlements mới có cái để giữ,
# nếu không widget sẽ không đồng bộ được với app chính.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_SRC="${1:-build/EldFolder.xcarchive/Products/Applications/EldFolder.app}"
rm -rf Payload EldFolder-unsigned.ipa
mkdir Payload
ditto "$APP_SRC" Payload/EldFolder.app

# Ký widget trước, app chính sau (thứ tự inside-out)
codesign --force --sign - \
  --entitlements EldFolderWidget/EldFolderWidget.entitlements \
  Payload/EldFolder.app/PlugIns/EldFolderWidget.appex
codesign --force --sign - \
  --entitlements EldFolder/EldFolder.entitlements \
  Payload/EldFolder.app

# Kiểm chứng App Group đã nhúng, thiếu là fail build luôn
for target in Payload/EldFolder.app Payload/EldFolder.app/PlugIns/EldFolderWidget.appex; do
  if ! codesign -d --entitlements :- "$target" 2>/dev/null \
       | grep -q "group.site.eldrie.eldfolder"; then
    echo "ERROR: App Group entitlement missing in $target" >&2
    exit 1
  fi
done

ditto -c -k --sequesterRsrc --keepParent Payload EldFolder-unsigned.ipa
ls -lh EldFolder-unsigned.ipa
