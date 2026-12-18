import Foundation
import WidgetKit

/// Lưu dữ liệu vào App Group để app chính và widget đọc chung.
/// QUAN TRỌNG khi ký IPA: giữ entitlement App Group
/// `group.site.eldrie.eldfolder` cho cả app và widget extension.
/// Mất App Group thì widget chỉ hiện thư mục mẫu.
enum FolderStore {
    static let appGroupID = "group.site.eldrie.eldfolder"
    private static let foldersKeyV2 = "folders.v2"
    private static let foldersKeyV1 = "folders.v1"
    private static let settingsKey = "settings.v1"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    // MARK: Thư mục

    static func load() -> [Folder] {
        if let folders = decodeFolders(key: foldersKeyV2), !folders.isEmpty {
            return folders.sorted { $0.sortOrder < $1.sortOrder }
        }
        // Di trú dữ liệu v1 (model tự xử lý khóa cũ khi decode)
        if let migrated = decodeFolders(key: foldersKeyV1), !migrated.isEmpty {
            save(migrated)
            return migrated
        }
        return [Folder.sample]
    }

    private static func decodeFolders(key: String) -> [Folder]? {
        guard let data = defaults.data(forKey: key) else { return nil }
        // JSON hỏng/thiếu trường: trả nil thay vì crash
        return try? JSONDecoder().decode([Folder].self, from: data)
    }

    /// Mọi lần lưu đều làm mới widget.
    static func save(_ folders: [Folder]) {
        var normalized = folders
        for i in normalized.indices { normalized[i].sortOrder = i }
        if let data = try? JSONEncoder().encode(normalized) {
            defaults.set(data, forKey: foldersKeyV2)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Cài đặt

    static func loadSettings() -> AppSettings {
        guard let data = defaults.data(forKey: settingsKey),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return settings
    }

    static func saveSettings(_ settings: AppSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: settingsKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
