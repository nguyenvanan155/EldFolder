import SwiftUI

struct LaunchSettings: View {
    @Binding var folder: Folder
    var body: some View {
        List {
            Section {
                Text("Chọn cột mở nhanh nhất trong widget Test A/B/C cho từng app. Tự động dùng A khi có liên kết phù hợp, C cho các scheme khác.")
                Text("Sao chép lại mã thư mục sau khi đổi, rồi dán vào FolderX • Thư mục.").foregroundStyle(.secondary)
            }
            ForEach($folder.apps) { $app in
                if !app.isSpacer {
                    HStack {
                        AppIconView(app:app,size:34)
                        VStack(alignment:.leading) {
                            Text(app.name).lineLimit(1)
                            Text(app.launchRoute?.url.host?.isEmpty == false ? (app.launchRoute?.url.host ?? "") : (app.launchRoute?.url.scheme ?? "Chưa có liên kết"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if LaunchRoute.resolve(app.targetString,.intent)?.method == .intent &&
                            LaunchRoute.resolve(app.targetString,.scheme)?.method == .scheme {
                            Picker("Cách mở",selection:$app.openingMethod) {
                                ForEach(OpeningMethod.allCases,id:\.rawValue) { m in
                                    Text(m.title).tag(m)
                                }
                            }.labelsHidden()
                        } else {
                            Text(app.launchRoute?.method.title ?? "—").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }.navigationTitle("Cách mở ứng dụng").navigationBarTitleDisplayMode(.inline)
    }
}

struct LaunchMonitor: View {
    @AppStorage("foregroundCount") private var count = 0
    var body: some View {
        Section("Kiểm tra mở trực tiếp") {
            LabeledContent("Số lần FolderX vào tiền cảnh",value:String(count))
            Button("Đặt lại về 0") { count = 0 }
            Text("Về Home, chạm một icon, sau đó tự mở FolderX một lần. Nếu chỉ thấy 1 và app đích mở ngay, FolderX không ghi nhận lần kích hoạt trung gian nào. Bộ đếm không phát hiện Safari hay hộp thoại iOS.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
