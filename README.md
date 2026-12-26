# FolderX Direct · iPhone 15 Plus · iOS 27.0.1

Bản thử cơ chế mở app từ widget. Mỗi widget có 9 ô tên, chưa có icon thật. Không cần App Groups, thông báo, Shortcuts tự tạo hay URL scheme. Chưa chạy thử trên iPhone. Đây là mã nguồn, không phải IPA đã ký.

## Thử nghiệm
1. Mở FolderX một lần. Thêm widget nhỏ FolderX Direct. Nhấn giữ → Sửa tiện ích → chọn ứng dụng đã cài cho ô 1, 2 và 3. Ví dụ Máy tính, Zalo và YouTube nếu có. Không chọn phím tắt tùy chỉnh khi đo mở app. Ô chưa chọn chỉ hiện số, chạm vùng trống có thể mở app chính.
2. Mở FolderX, đặt lại bộ đếm. Về Home, chạm một ô đã chọn. Xem app nào hiện đầu tiên và có yêu cầu xác nhận nào không. Tự quay màn hình nếu cần. Sau đó trở về Home và tự mở FolderX đúng 1 lần.
3. Kỳ vọng bộ đếm bằng 1 và video không thấy FolderX, Safari hay Phím tắt. Đếm số lần vào trạng thái active không chứng minh không có tiến trình nền. Thử lại khi app đích đã đóng và khi đang ở nền. Thử thêm hai kích cỡ vừa và lớn, mỗi widget cấu hình riêng.
4. Nếu thiếu widget, kiểm tra bản ký còn .appex và đủ profile. Nếu danh sách chọn không hiện, kiểm tra nhật ký build AppIntents, số phiên bản iOS, thử xóa và thêm lại riêng widget.

Tài liệu Apple https://developer.apple.com/documentation/appintents/runsystemshortcutintent
Runner https://blog.github.com/changelog/2026-10-15-xcode-27-runner-image-generally-available/
