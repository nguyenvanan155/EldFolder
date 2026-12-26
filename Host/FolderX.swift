import SwiftUI

@main
struct FolderX: App {
    var body: some Scene {
        WindowGroup { TestGuide() }
    }
}

private struct TestGuide: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("visits") private var visits = 0
    @State private var armed = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Mở trực tiếp  ·  iOS 27", systemImage: "square.grid.3x3.fill")
                        .font(.headline).foregroundStyle(.indigo)
                    Text("1. Về màn hình chính, nhấn giữ và thêm tiện ích FolderX Direct.")
                    Text("2. Nhấn giữ tiện ích, chọn Sửa tiện ích. Chọn một ứng dụng đã cài cho từng ô, theo thứ tự từ trái sang phải.")
                    Text("3. Chạm ô có tên ứng dụng. Ô số là vị trí chưa cấu hình.")
                }
                Section("Kiểm tra app trung gian") {
                    LabeledContent("Số lần FolderX vào tiền cảnh", value: String(visits))
                    Button("Đặt lại về 0") {
                        visits = 0
                        armed = true
                    }
                    if armed { Text("Đã đặt lại. Hãy trở về màn hình chính.").foregroundStyle(.secondary) }
                    Text("Sau khi đặt lại, về Home, chạm một ô có tên, rồi tự mở lại FolderX đúng một lần. Nếu chỉ thấy 1, lần mở thủ công là lần duy nhất được ghi nhận. Nếu thấy 2 trở lên, hãy xem lại video màn hình.")
                    Text("Thử với ứng dụng thông thường. Một phím tắt cần nhập liệu có thể mở Phím tắt. Bộ đếm chỉ đo trạng thái hoạt động của FolderX.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("FolderX")
        }
        .onChange(of: phase, initial: true) { _, newPhase in
            if newPhase == .active {
                visits += 1
                armed = false
            }
        }
    }
}
