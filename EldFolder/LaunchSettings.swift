import SwiftUI

struct LaunchSettings: View {
    @Binding var folder: Folder
    var body: some View {
        List {
            Section {
                Text("Tự động dùng D khi có Bundle ID. Nếu D không mở, chọn E để thử chạy nền. A/B/C là các cách cũ dùng liên kết.")
                Text("Sao chép lại mã thư mục sau khi đổi, rồi dán vào FolderX • Thư mục.").foregroundStyle(.secondary)
            }
            ForEach($folder.apps) { $app in
                if !app.isSpacer {
                    HStack {
                        AppIconView(app:app,size:34)
                        VStack(alignment:.leading) {
                            Text(app.name).lineLimit(1)
                            Text(app.bundleID ?? app.targetString).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Picker("Cách mở",selection:$app.openingMethod) {
                            Text("Tự động").tag(OpeningMethod.auto)
                            if validBundle(app.bundleID ?? "") {
                                Text("D · Widget").tag(OpeningMethod.widgetBundle)
                                Text("E · Chạy nền").tag(OpeningMethod.backgroundBundle)
                            }
                            if !app.targetString.isEmpty {
                                Text("A · HTTPS").tag(OpeningMethod.intent)
                                Text("B · Link").tag(OpeningMethod.link)
                                Text("C · Scheme").tag(OpeningMethod.scheme)
                            }
                        }.labelsHidden()
                    }
                }
            }
        }.navigationTitle("Cách mở ứng dụng").navigationBarTitleDisplayMode(.inline)
    }
}

struct LaunchMonitor: View {
    @AppStorage("recentLaunchStatus") private var last = "Chưa thử"
    @AppStorage("foregroundCount") private var count = 0
    var body: some View {
        Section("Kiểm tra mở trực tiếp") {
            LabeledContent("Lần thử nền / trong app",value:last)
            LabeledContent("Số lần FolderX vào tiền cảnh",value:String(count))
            Button("Đặt lại về 0") { count = 0 }
            Text("Về Home, chạm một icon, sau đó tự mở FolderX một lần. Nếu chỉ thấy 1 và app đích mở ngay, FolderX không ghi nhận lần kích hoạt trung gian nào. Bộ đếm không phát hiện Safari hay hộp thoại iOS.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
