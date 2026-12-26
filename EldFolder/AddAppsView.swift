import PhotosUI
import SwiftUI
import UIKit

struct AddAppsView: View {
    @Environment(\.dismiss) private var dismiss
    let onAdd: ([AppItem]) -> Void

    var body: some View {
        TabView {
            AppStoreSearchView(onAdd: finish)
                .tabItem { Label("App Store", systemImage: "magnifyingglass") }
            InstalledScanView(onAdd: finish)
                .tabItem { Label("addApps.installed", systemImage: "iphone") }
            ManualAddView(onAdd: finish)
                .tabItem { Label("addApps.manual", systemImage: "link") }
        }
    }

    private func finish(_ apps: [AppItem]) {
        onAdd(apps)
        dismiss()
    }
}

// MARK: - a) Quét app đã cài từ danh mục đóng gói

private enum InstallState { case installed, notInstalled, unknown }

struct InstalledScanView: View {
    let onAdd: ([AppItem]) -> Void
    @State private var search = ""
    @State private var selected: Set<String> = []
    @State private var states: [String: InstallState] = [:]
    @Environment(\.dismiss) private var dismiss

    private static let declaredSchemes: Set<String> = Set(
        (Bundle.main.object(forInfoDictionaryKey: "LSApplicationQueriesSchemes")
         as? [String]) ?? [])

    /// Tính trạng thái cài đặt một lần, không gọi canOpenURL
    /// trong lúc render/sắp xếp.
    private func computeStates() {
        var result: [String: InstallState] = [:]
        for entry in AppCatalog.all {
            if Self.declaredSchemes.contains(entry.schemeName),
               let url = URL(string: entry.urlScheme) {
                result[entry.id] = UIApplication.shared.canOpenURL(url)
                    ? .installed : .notInstalled
            } else {
                result[entry.id] = .unknown
            }
        }
        states = result
    }

    private var filtered: [CatalogEntry] {
        let base = search.isEmpty ? AppCatalog.all
            : AppCatalog.all.filter { $0.name.localizedCaseInsensitiveContains(search) || ($0.bundleID?.localizedCaseInsensitiveContains(search) ?? false) || $0.urlScheme.localizedCaseInsensitiveContains(search) }
        // App đã cài lên đầu
        return base.sorted {
            (states[$0.id] == .installed ? 0 : 1) < (states[$1.id] == .installed ? 0 : 1)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(filtered) { entry in
                        row(entry)
                    }
                } footer: {
                    Text("addApps.scanHint")
                }
            }
            .searchable(text: $search, prompt: Text("addApps.search"))
            .navigationTitle("addApps.installed")
            .onAppear { if states.isEmpty { computeStates() } }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        computeStates()
                        Haptics.tap()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("settings.rescan")
                }
                ToolbarItem(placement: .bottomBar) {
                    Button(String(format: String(localized: "addApps.addSelected"),
                                  selected.count)) {
                        let picked = AppCatalog.all
                            .filter { selected.contains($0.id) }
                            .map { $0.makeAppItem() }
                        onAdd(picked)
                    }
                    .disabled(selected.isEmpty)
                    .font(.headline)
                }
            }
        }
    }

    private func row(_ entry: CatalogEntry) -> some View {
        let installState = states[entry.id] ?? .unknown
        return Button {
            if selected.contains(entry.id) {
                selected.remove(entry.id)
            } else {
                selected.insert(entry.id)
            }
        } label: {
            HStack(spacing: 12) {
                AppIconView(app: entry.makeAppItem(), size: 38)
                VStack(alignment: .leading) {
                    Text(entry.name).foregroundStyle(.primary)
                    Text(entry.urlScheme)
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                badge(installState)
                Image(systemName: selected.contains(entry.id)
                      ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected.contains(entry.id)
                                     ? Color.accentColor : .secondary)
            }
        }
    }

    @ViewBuilder
    private func badge(_ state: InstallState) -> some View {
        switch state {
        case .installed:
            Text("addApps.installedBadge")
                .font(.caption2).foregroundStyle(.green)
        case .notInstalled:
            Text("addApps.notInstalledBadge")
                .font(.caption2).foregroundStyle(.secondary)
        case .unknown:
            Text("addApps.unknownBadge")
                .font(.caption2).foregroundStyle(.orange)
        }
    }
}

// MARK: - c) Thêm thủ công

struct ManualAddView: View {
    let onAdd: ([AppItem]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var scheme = ""
    @State private var bundle = ""
    @State private var result = ""
    private var bid: String { bundle.trimmingCharacters(in:.whitespacesAndNewlines) }
    private var schemeURL: URL? { LaunchRoute.resolve(AppItem.normalizedScheme(scheme),.scheme)?.url }
    private var canSave: Bool {
        if name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return false }
        if itemType != 0 { return !scheme.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
        return (bid.isEmpty || validBundle(bid)) && (scheme.isEmpty || schemeURL != nil) && (validBundle(bid) || schemeURL != nil)
    }
    @State private var photoItem: PhotosPickerItem?
    @State private var iconImage: UIImage?
    @State private var itemType = 0 // 0 app, 1 web, 2 phím tắt

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("manual.type", selection: $itemType) {
                        Text("manual.type.app").tag(0)
                        Text("manual.type.web").tag(1)
                        Text("manual.type.shortcut").tag(2)
                    }
                    .pickerStyle(.segmented)
                    TextField("manual.name", text: $name)
                    if itemType == 0 {
                        Text("Bundle ID").font(.subheadline.bold())
                        TextField("com.example.app",text:$bundle)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                        Button("Thử mở bằng Bundle ID",systemImage:"play.fill") {
                            result = LaunchCheck.request(bid,from:"App")
                        }.disabled(!validBundle(bid)).buttonStyle(.borderless)
                        Text("URL Scheme").font(.subheadline.bold())
                    }
                    TextField(itemType == 1 ? "manual.url"
                              : itemType == 2 ? "manual.shortcutName" : "manual.scheme",
                              text: $scheme)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if itemType == 0 {
                        Button("Thử mở bằng URL Scheme",systemImage:"play.fill") {
                            guard let url = schemeURL else { return }
                            UIApplication.shared.open(url) { success in
                                result = success ? "Đã gửi URL" : "iOS không mở được URL"
                            }
                        }.disabled(schemeURL == nil).buttonStyle(.borderless)
                        if !result.isEmpty { Text(result).font(.caption).foregroundStyle(.secondary) }
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        HStack {
                            Label("manual.chooseIcon", systemImage: "photo.on.rectangle")
                            Spacer()
                            if let iconImage {
                                Image(uiImage: iconImage)
                                    .resizable().scaledToFill()
                                    .frame(width: 36, height: 36)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                } footer: {
                    Text(itemType == 0 ? "Chỉ cần Bundle ID hoặc URL Scheme. Nếu có cả hai, widget ưu tiên Bundle ID." : "Nhập tên và địa chỉ trang hoặc tên phím tắt.")
                }
            }
            .navigationTitle("addApps.manual")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.add") {
                        let raw = scheme.trimmingCharacters(in: .whitespaces)
                        let finalScheme: String
                        switch itemType {
                        case 1:
                            finalScheme = raw.hasPrefix("http") ? raw : "https://" + raw
                        case 2:
                            let encoded = raw.addingPercentEncoding(
                                withAllowedCharacters: .urlQueryAllowed) ?? raw
                            finalScheme = "shortcuts://run-shortcut?name=" + encoded
                        default:
                            finalScheme = raw
                        }
                        var item = AppItem(
                            name: name.trimmingCharacters(in: .whitespaces),
                            urlScheme: finalScheme, bundleID: itemType == 0 && !bid.isEmpty ? bid : nil)
                        if let iconImage {
                            if let jpeg = iconImage.widgetJPEG() { item.custom = CustomIcons(light:IconVariant(photo:jpeg)) }
                            let fileName = "app-\(item.id).png"
                            if IconStore.save(image: iconImage,
                                              fileName: fileName) != nil {
                                item.iconFileName = fileName
                            }
                        }
                        onAdd([item])
                    }
                    .disabled(!canSave)
                }
            }
            .onChange(of: itemType) { scheme = ""; result = "" }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        let decoded = await Task.detached {
                            UIImage(data: data)?.centerCroppedSquare()
                        }.value
                        iconImage = decoded
                    }
                    photoItem = nil
                }
            }
        }
    }
}
