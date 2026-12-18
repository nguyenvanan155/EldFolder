import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var folders: [Folder]
    @State private var settings = FolderStore.loadSettings()
    @State private var confirmingClearCache = false
    @State private var scanResult: String?
    @State private var cacheBytes: Int64 = IconStore.cacheSizeBytes()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("settings.defaultGrid", selection: $settings.defaultGridSize) {
                        ForEach(GridSize.allCases) { size in
                            Text(size == .auto ? String(localized: "grid.auto")
                                 : size.rawValue.replacingOccurrences(of: "x", with: "×"))
                                .tag(size)
                        }
                    }
                    Toggle("settings.haptics", isOn: $settings.hapticsEnabled)
                } footer: {
                    Text("settings.defaultGridHint")
                }

                Section {
                    Button("settings.rescan") { rescan() }
                    HStack {
                        Text("settings.lastScan")
                        Spacer()
                        Text(settings.lastScanDate?.formatted(
                            date: .abbreviated, time: .shortened)
                            ?? String(localized: "settings.never"))
                            .foregroundStyle(.secondary)
                    }
                    if let scanResult {
                        Text(scanResult)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("addApps.scanHint")
                }

                Section {
                    HStack {
                        Text("settings.iconCacheSize")
                        Spacer()
                        Text(ByteCountFormatter.string(
                            fromByteCount: cacheBytes, countStyle: .file))
                            .foregroundStyle(.secondary)
                    }
                    Button("settings.clearIconCache", role: .destructive) {
                        confirmingClearCache = true
                    }
                }
            }
            .navigationTitle("settings.title")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                }
            }
            .confirmationDialog("settings.clearIconCacheWarning",
                                isPresented: $confirmingClearCache,
                                titleVisibility: .visible) {
                Button("settings.clearIconCache", role: .destructive) {
                    IconStore.clearAll()
                    // Gỡ tham chiếu icon cũ để app tải lại khi mở thư mục;
                    // ảnh thư mục tự chọn được giữ nguyên
                    for i in folders.indices {
                        for j in folders[i].apps.indices {
                            folders[i].apps[j].iconFileName = nil
                        }
                    }
                    cacheBytes = 0
                }
                Button("common.cancel", role: .cancel) {}
            }
            .onChange(of: settings) { oldValue, newValue in
                // Chỉ reload widget khi cỡ lưới mặc định đổi;
                // quét lại/rung không cần reload
                FolderStore.saveSettings(
                    newValue,
                    reloadWidget: oldValue.defaultGridSize != newValue.defaultGridSize)
            }
        }
    }

    /// Quét lại: chỉ 50 scheme khai trong LSApplicationQueriesSchemes
    /// mới kiểm tra được bằng canOpenURL.
    private func rescan() {
        let declared = Set((Bundle.main.object(
            forInfoDictionaryKey: "LSApplicationQueriesSchemes") as? [String]) ?? [])
        let checkable = AppCatalog.all.filter { declared.contains($0.schemeName) }
        let installed = checkable.filter { entry in
            guard let url = URL(string: entry.urlScheme) else { return false }
            return UIApplication.shared.canOpenURL(url)
        }
        settings.lastScanDate = .now
        scanResult = String(format: String(localized: "settings.scanResult"),
                            installed.count, checkable.count)
        Haptics.tap()
    }
}
