import Foundation
import WidgetKit

/// Lưu dữ liệu vào App Group để app chính và widget đọc chung.
/// QUAN TRỌNG khi ký IPA: giữ entitlement App Group
/// `group.site.eldrie.eldfolder` cho cả app và widget extension.
/// Mất App Group thì widget chỉ hiện thư mục mẫu — app chính sẽ
/// hiện cảnh báo khi phát hiện container không khả dụng.
enum FolderStore {
    /// App Group mặc định. Khi ký bằng chứng chỉ có profile chỉ cho
    /// phép nhóm khác, app tự đọc nhóm được cấp từ
    /// embedded.mobileprovision để khớp với entitlements đã ký.
    static let appGroupID: String = {
        let fallback = "group.site.eldrie.eldfolder"
        if FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: fallback) != nil {
            return fallback
        }
        for candidate in provisionedAppGroups() {
            if FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: candidate) != nil {
                return candidate
            }
        }
        return fallback
    }()

    private static func provisionedAppGroups() -> [String] {
        guard let url = Bundle.main.url(forResource: "embedded",
                                        withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .isoLatin1) else { return [] }
        let pattern = #"group\.[A-Za-z0-9][A-Za-z0-9.-]*"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var seen: [String] = []
        for match in regex.matches(in: text, range: range) {
            if let r = Range(match.range, in: text) {
                let group = String(text[r])
                if !seen.contains(group) { seen.append(group) }
            }
        }
        return seen
    }
    private static let foldersKeyV2 = "folders.v2"
    private static let foldersKeyV1 = "folders.v1"
    private static let settingsKey = "settings.v1"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    /// false khi entitlement App Group bị tool ký gỡ mất.
    static var isAppGroupAvailable: Bool { containerURL != nil }

    // MARK: Thư mục

    /// - Parameter migrate: chỉ app chính mới di trú dữ liệu v1;
    ///   widget chỉ đọc, tránh ghi + reload ngay trong timeline.
    static func load(migrate: Bool = false) -> [Folder] {
        if let data = defaults.data(forKey: foldersKeyV2) {
            // Key tồn tại: tôn trọng cả danh sách rỗng (xóa hết thư mục
            // không làm thư mục mẫu sống lại).
            if let folders = decodeFolders(data) {
                return folders.sorted { $0.sortOrder < $1.sortOrder }
            }
            backupCorruptData(data)
            return [Folder.sample]
        }
        if let data = defaults.data(forKey: foldersKeyV1),
           let migrated = decodeFolders(data), !migrated.isEmpty {
            if migrate { save(migrated) }
            return migrated.sorted { $0.sortOrder < $1.sortOrder }
        }
        return [Folder.sample]
    }

    /// Decode "lossy": một thư mục hỏng không làm mất cả danh sách.
    private static func decodeFolders(_ data: Data) -> [Folder]? {
        struct LossyFolder: Decodable {
            let folder: Folder?
            init(from decoder: Decoder) throws {
                folder = try? Folder(from: decoder)
            }
        }
        guard let decoded = try? JSONDecoder().decode([LossyFolder].self, from: data) else {
            return nil
        }
        return decoded.compactMap(\.folder)
    }

    private static func backupCorruptData(_ data: Data) {
        let key = "folders.backup.\(Int(Date().timeIntervalSince1970))"
        if defaults.data(forKey: key) == nil {
            defaults.set(data, forKey: key)
        }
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

    private static var cachedSettings: AppSettings?

    static func loadSettings() -> AppSettings {
        if let cachedSettings { return cachedSettings }
        let settings: AppSettings
        if let data = defaults.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = decoded
        } else {
            settings = AppSettings()
        }
        cachedSettings = settings
        return settings
    }

    static func saveSettings(_ settings: AppSettings, reloadWidget: Bool = true) {
        cachedSettings = settings
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: settingsKey)
        }
        if reloadWidget {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
