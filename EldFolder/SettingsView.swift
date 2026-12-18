import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = FolderStore.loadSettings()
    @State private var scanResult: String?
    @State private var cacheBytes: Int64 = IconStore.cacheSizeBytes()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("settings.defaultGrid", selection: $settings.defaultGridSize) {
                        ForEach(GridSize.allCases) { size in
                            Text(size == .auto ? String(localized: "grid.auto") : size.rawValue)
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
                        IconStore.clearAll()
                        cacheBytes = 0
                    }
                }
            }
            .navigationTitle("settings.title")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                }
            }
            .onChange(of: settings) { _, newValue in
                FolderStore.saveSettings(newValue)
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
