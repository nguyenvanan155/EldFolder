# EldFolder — Kế hoạch nâng cấp "bản Premium" (So sánh với MiniFolder 3.7.1)

## Trạng thái hiện tại của EldFolder (đã có sẵn)
- Widget small/medium/large + lock screen (accessory), lưới Auto/2x2/3x3/4x4/3x7.
- Không giới hạn số thư mục / số app trong thư mục (bản MiniFolder free giới hạn — EldFolder KHÔNG giới hạn).
- Icon thật qua iTunes Lookup + cache PNG trong App Group (Icons/), 318 app trong Catalog.json.
- Trình sửa kiểu thư mục: SF Symbol, emoji, gradient 2 màu, ảnh Photos cắt vuông, nền trong suốt/frosted.
- Song ngữ Việt/Anh (70 khóa), dữ liệu v1 tự di trú, JSON hỏng không crash.

## Việc cần làm để "giống hệt MiniFolder bản Premium"
### 1. Icon pack (MiniFolder bán làm premium)
- Thêm bộ icon thư mục đóng gói: đặt PNG/SVG vào `Shared/BundledIcons/` (thư mục đã chuẩn bị sẵn, build thành resource folder cho cả app + widget).
- Mở rộng `FolderIconKind` thêm `.bundledIcon` với `bundledIconName: String?` (thêm 2 field + coding keys + default trong `init(from:)` của `FolderStyle` trong Shared/Models.swift).
- UI chọn icon: thêm tab "Gói icon" trong FolderStyleEditorView, lưới asset, xem trước.

### 2. Mở app bằng UIApplication thay vì Link cho widget (trải nghiệm MiniFolder)
- MiniFolder mở app bằng scheme và có phản hồi thất bại. WidgetKit Link không báo lỗi — giữ nguyên Link (giới hạn iOS), nhưng trong app chính đã có fallback App Store.
- Tùy chọn "Mở qua EldFolder" (App Intent mở app trong tiến trình chính) để có fallback: thêm AppIntent `OpenAppIntent` dùng `UIApplication.shared.open` — chỉ hoạt động trên iOS 17+ với widget tương tác (interactive widgets).

### 3. App Lock (Face ID/PIN) — tính năng premium điển hình
- Thêm `LocalAuthentication` trong EldFolderApp.swift: khóa app khi vào background > X giây, cấu hình trong SettingsView.

### 4. Sao lưu / khôi phục (premium thứ hai của MiniFolder)
- Export/Import JSON của thư mục qua ShareLink + fileImporter trong SettingsView. Dữ liệu đã là Codable nên chỉ cần encode [Folder].

### 5. Số lượng app trong 1 widget lớn
- Đã hỗ trợ 3x7 = 21 ô; nếu muốn "giống hệt" 6x6=36 trên widget large: thêm case `sixBySix = "6x6"` vào GridSize (columns/rows = 6, chỉ cho systemLarge).

## Build IPA (không cần Mac)
1. Đẩy thư mục này lên repo GitHub (nhánh main).
2. Workflow `.github/workflows/build-ipa.yml` tự build trên máy macOS của GitHub (tab Actions).
3. Tải artifact `EldFolder-unsigned.ipa`.
4. Ký bằng AltStore/SideStore/Feather/eSign với chứng chỉ của đồng chí.
5. QUAN TRỌNG: khi ký phải GIỮ entitlement App Group `group.site.eldrie.eldfolder` cho cả app và widget — mất là widget chỉ hiện thư mục mẫu.

## Lưu ý iOS (đã xử lý trong code, không bỏ qua)
- LSApplicationQueriesSchemes tối đa 50 scheme — 50 app đầu Catalog mới quét được "đã cài chưa".
- Không API công khai liệt kê app đã cài / lấy icon app khác.
- Scheme best-effort: app đổi scheme thì ô đó không mở; sửa tay trong editor.
