# EldFolder

App iOS gom nhiều app vào một widget kiểu MiniFolder: widget nhỏ 9 app (3×3),
vừa 18 app (6×3), lớn 36 app (6×6). Chạm vào ô là mở app đích luôn.
Chạy từ **iOS 17** trở lên (cả iPhone XS lẫn 15 Plus đều dùng được).

## Tính năng v1

- Tạo nhiều thư mục, mỗi widget chọn một thư mục riêng
  (giữ lâu vào widget → **Sửa widget** → chọn thư mục).
- Thêm app từ danh mục có sẵn ~35 app (Facebook, Zalo, TikTok, Shopee...)
  hoặc thêm tùy chỉnh bằng URL scheme / link https.
- Kéo sắp xếp thứ tự, đổi màu nền widget, nền trong suốt.
- Dữ liệu chia sẻ app ↔ widget qua App Group.

## Giới hạn của iOS (app launcher nào cũng vậy)

- Không liệt kê được app đã cài, không lấy được icon thật của app khác.
  Ô app dùng biểu tượng SF Symbol + màu thương hiệu, hoặc chữ cái đầu.
- Mở app đích bằng **URL scheme**. App nào không có scheme công khai
  hoặc đổi scheme thì ô đó bấm không mở được; sửa scheme tay trong app.
- App đích chưa cài thì chạm vào ô sẽ không có gì xảy ra.

## Build IPA

Máy build phải là macOS (Xcode chỉ chạy trên Mac). Hai đường:

### 1. GitHub Actions (không cần Mac)

Đẩy thư mục này lên một repo GitHub, workflow
`.github/workflows/build-ipa.yml` sẽ tự build trên máy macOS của GitHub
khi push lên `main` hoặc chạy tay ở tab **Actions**.
Kết quả tải ở mục **Artifacts**: `EldFolder-unsigned.ipa`.

### 2. Máy Mac có Xcode

```bash
bash scripts/build-unsigned-ipa.sh
```

Hoặc mở bằng Xcode: `brew install xcodegen && xcodegen generate`,
mở `EldFolder.xcodeproj`, chọn team ký của bạn rồi Archive.

## Ký và cài

IPA xuất ra là **chưa ký**, phải ký lại bằng AltStore / SideStore /
Feather / eSign (chứng chỉ của bạn) rồi mới cài được.

⚠️ Quan trọng: khi ký phải **giữ entitlement App Group**
`group.site.eldrie.eldfolder` cho cả app chính và widget extension.
Nếu tool ký gỡ mất App Group, widget không đọc được thư mục bạn tạo
và sẽ hiện thư mục mẫu. Feather/eSign thường giữ entitlements;
AltStore/SideStore ký bằng Apple ID cá nhân cũng hỗ trợ App Group.

Nếu đổi bundle ID khi ký (một số tool tự đổi), nhớ đổi luôn App Group
cho khớp ở cả hai target, hoặc giữ nguyên bundle ID
`site.eldrie.eldfolder`.

## Cấu trúc

```
Shared/            Models, FolderStore (App Group), danh mục app + scheme
EldFolder/         App chính SwiftUI: quản lý thư mục
EldFolderWidget/   WidgetKit extension: lưới app, chạm mở bằng Link
project.yml        Cấu hình XcodeGen sinh .xcodeproj
scripts/           Script build IPA chưa ký trên Mac
.github/workflows/ Build IPA bằng GitHub Actions
```

## Thêm app vào danh mục có sẵn

Sửa `Shared/AppCatalog.swift` (thêm một dòng) và thêm scheme vào
`LSApplicationQueriesSchemes` trong `project.yml` nếu muốn kiểm tra
"đã cài chưa" (giới hạn 50 scheme).

## v2 (18/12/2026)

- Model mới: `Folder { id, name, apps, style, sortOrder }`,
  `AppItem { id, name, urlScheme, bundleID?, trackID?, appStoreURL?,
  iconFileName?, artworkURL?, symbol, colorHex }`,
  `FolderStyle { iconKind, symbolName, emoji, colorHex1/2,
  customImageFileName?, cornerStyle, transparent }`.
  Dữ liệu v1 tự di trú, JSON hỏng không crash. Mọi lần lưu đều
  `WidgetCenter.shared.reloadAllTimelines()`. Không giới hạn số
  thư mục/app, không paywall.
- UI: danh sách thư mục tạo/đổi tên/xóa/kéo sắp xếp/nhân bản;
  chi tiết thư mục thêm/xóa/kéo app, chạm để mở thử; trình sửa
  icon thư mục (SF Symbol, emoji, gradient 2 màu, ảnh Photos cắt
  vuông lưu App Group) có xem trước; Cài đặt: cỡ lưới mặc định,
  rung, quét lại app đã cài, xóa cache icon.
- Thêm app 3 cách: (a) quét danh mục đóng gói `Catalog.json`
  (318 app) chọn nhiều + tìm kiếm; (b) tìm App Store qua iTunes
  Search API theo vùng máy, tải icon cache, xác nhận scheme,
  không scheme thì mở trang App Store; (c) thủ công + icon Photos.
  Icon thật tự tải qua iTunes Lookup (bundleID/trackID) và cache
  PNG trong App Group `Icons/` cho widget render.
- Widget small/medium/large, cấu hình AppIntent: chọn thư mục +
  cỡ lưới Auto/2×2/3×3/4×4/3×7. Nền gradient theo style thư mục,
  kiểu góc, sáng/tối, tăng tương phản. Timeline tĩnh.
- Song ngữ Việt/Anh: `Shared/Localizable.xcstrings` (70 khóa),
  dùng chung cho app và widget.

### Giới hạn iOS cần biết (đã xử lý trong code)

- `LSApplicationQueriesSchemes` tối đa **50 scheme**: chỉ 50 app
  đầu danh mục kiểm tra được "đã cài chưa" bằng `canOpenURL`,
  còn lại hiện "Không rõ" nhưng vẫn thêm được. Không có API công
  khai liệt kê app đã cài hay lấy icon app khác.
- Widget `Link` không báo khi scheme mở thất bại, nên không có
  fallback tự động sau khi chạm: ô có scheme thì mở scheme, không
  scheme thì mở trang App Store. Trong app chính, mở thử có
  fallback App Store thật.
- Scheme trong danh mục là best-effort (một số app đổi scheme theo
  phiên bản); sửa tay được khi thêm thủ công/App Store search.
- Ký bằng Apple ID miễn phí (AltStore/SideStore): App Group dùng
  được, không cần entitlement nào khác (không push/iCloud).
  PhotosPicker không cần quyền thư viện ảnh. Vẫn phải giữ App
  Group khi ký như mục trên.
- Danh mục mở rộng 187 → 318 app (thêm ngân hàng/ví VN, mua sắm
  và đời sống VN, giải trí/học tập, game, crypto, du lịch, sức
  khỏe). 50 scheme đầu giữ nguyên nên phần quét "đã cài" không đổi.
