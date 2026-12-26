import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var folders: [Folder]
    @State private var settings = FolderStore.loadSettings()
    @State private var confirmingClearCache = false
    @State private var importingBackup = false
    @State private var backupMessage: String?
    @State private var scanResult: String?
    @State private var cacheBytes: Int64 = IconStore.cacheSizeBytes()

    var body: some View {
        NavigationStack {
            Form {
                LaunchMonitor()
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
            Section {
                ShareLink(item: backupFileURL()) {
                    Label("settings.exportBackup", systemImage: "square.and.arrow.up")
                }
                Button {
                    importingBackup = true
                } label: {
                    Label("settings.importBackup", systemImage: "square.and.arrow.down")
                }
                if let backupMessage {
                    Text(backupMessage).font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("settings.title")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                }
            }
            .fileImporter(isPresented: $importingBackup,
                          allowedContentTypes: [.json]) { result in
                importBackup(result)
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

    private func backupFileURL() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("EldFolder-backup.json")
        if let data = try? JSONEncoder().encode(folders) {
            try? data.write(to: url, options: .atomic)
        }
        return url
    }

    private func importBackup(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              var imported = try? JSONDecoder().decode([Folder].self, from: data) else {
            backupMessage = String(localized: "settings.importFailed")
            return
        }
        // Icon sẽ tải lại từ App Store khi mở từng thư mục
        for i in imported.indices {
            for j in imported[i].apps.indices {
                imported[i].apps[j].iconFileName = nil
            }
        }
        folders = imported
        backupMessage = String(localized: "settings.importDone")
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
