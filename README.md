# FolderX 0.4 · iOS 27

Build unsigned trên nhánh test/direct-ios27. Giữ PlugIns khi ký. App chính và widget dùng ID local.folderx.direct và local.folderx.direct.widget.

1. Mở FolderX, chọn hoặc tạo thư mục, thêm app, kéo để đổi thứ tự, chỉnh nền. Sao chép mã tiện ích.
2. Thêm FolderX • Thư mục ở Home Screen. Nhấn giữ → Sửa tiện ích → dán mã. Dán lại khi đổi nội dung. Lưới tự động 9/18/36 vị trí, tùy chỉnh tới 7×7. Nút … mở các mục còn lại. Liên kết có thể mở web tùy app.
3. FolderX Direct là lựa chọn riêng cho iOS 27. Chọn Get Started → Open App… cho từng vị trí. Không chọn Open của Facebook/Instagram. Mã icon chỉ cung cấp ảnh dự phòng theo thứ tự, không gán hành động.
4. Mã chỉ lưu trên clipboard cục bộ 15 phút khi sao chép, có thể chứa URL cá nhân. Không chia sẻ mã. Widget không cần quyền App Groups.

## Kiểm tra mở app
Thêm widget FolderX • Test A/B/C. Các hàng là Facebook, Instagram và Messenger. A dùng OpenURLIntent với HTTPS, B dùng Link HTTPS, C dùng Link với scheme của app. Cả ba đều không yêu cầu tạo phím tắt. iOS quyết định cách xử lý. Chọn phương thức theo từng ứng dụng trong Cách mở của trình sửa và cập nhật mã widget Thư mục. Widget Direct cũ vẫn dành cho cấu hình thủ công.
