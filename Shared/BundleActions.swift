import Foundation
import AppIntents

enum LaunchCheck {
    static let key = "recentLaunchStatus"
    @MainActor static func request(_ identifier: String, from source: String) -> String {
        let status = validBundle(identifier) ? FXRequestLaunch(identifier) : -1
        let detail: String
        switch status {
        case 1: detail = "Đã gửi"
        case 0: detail = "Bị từ chối"
        case -1: detail = "ID không hợp lệ"
        case -2,-3: detail = "Thiếu API"
        default: detail = "Lỗi hệ thống"
        }
        let result = "\(source) · \(detail) · \(Date.now.formatted(.dateTime.hour().minute().second()))"
        UserDefaults.standard.set(result,forKey:key)
        return result
    }
}

// Widget and host each have their own sandbox. No shared container required.
struct WidgetBundleLaunch: AppIntent {
    static var title: LocalizedStringResource { "Mở app từ widget" }
    static var isDiscoverable: Bool { false }
    static var supportedModes: IntentModes { .background }
    static var allowedExecutionTargets: IntentExecutionTargets { .widgetKitExtension }
    @Parameter(title:"Bundle ID") var identifier: String
    init() {}
    init(_ value: String) { identifier = value }
    @MainActor func perform() async throws -> some IntentResult {
        _ = LaunchCheck.request(identifier, from:"D")
        return .result()
    }
}

struct BackgroundBundleLaunch: AppIntent {
    static var title: LocalizedStringResource { "Mở app từ nền" }
    static var isDiscoverable: Bool { false }
    static var supportedModes: IntentModes { .background }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
    @Parameter(title:"Bundle ID") var identifier: String
    init() {}
    init(_ value: String) { identifier = value }
    @MainActor func perform() async throws -> some IntentResult {
        _ = LaunchCheck.request(identifier, from:"E")
        return .result()
    }
}
