# FolderX 0.5 · iOS 27

Build unsigned trên nhánh test/direct-ios27. Giữ PlugIns khi ký. App chính và widget dùng ID local.folderx.direct và local.folderx.direct.widget.

1. Mở FolderX, chọn hoặc tạo thư mục, thêm app, kéo để đổi thứ tự, chỉnh nền. Sao chép mã tiện ích.
2. Thêm FolderX • Thư mục ở Home Screen. Nhấn giữ → Sửa tiện ích → dán mã. Dán lại khi đổi nội dung. Lưới tự động 9/18/36 vị trí, tùy chỉnh tới 7×7. Nút … mở các mục còn lại. Liên kết có thể mở web tùy app.
3. FolderX Direct là lựa chọn riêng cho iOS 27. Chọn Get Started → Open App… cho từng vị trí. Không chọn Open của Facebook/Instagram. Mã icon chỉ cung cấp ảnh dự phòng theo thứ tự, không gán hành động.
4. Mã chỉ lưu trên clipboard cục bộ 15 phút khi sao chép, có thể chứa URL cá nhân. Không chia sẻ mã. Widget không cần quyền App Groups.


## Bản thử Bundle ID
Trong Ứng dụng → Tìm trên App Store, tìm tên hoặc dán liên kết, chọn cửa hàng VN hoặc US và nhấn Mở thử. Dấu + thêm vào thư viện. Có thể dùng App Store ngay trong trình sửa thư mục.
Trong widget FolderX • Bundle ID, D yêu cầu mở ứng dụng từ tiến trình widget, E từ app chạy nền. Mỗi hàng có Facebook, Instagram và Messenger. Tự động ưu tiên D khi có ID. E hiển thị kết quả gần nhất ở Cài đặt. Nếu hệ thống từ chối, không có chuyển tiếp tự động.
Đây là bản cá nhân dùng phương thức riêng của LaunchServices. Không có quyền đặc biệt. Kết quả phụ thuộc iOS và môi trường ký. Không dành cho App Store.
