import Foundation
import SwiftUI
import UIKit
import WidgetKit

// MARK: - Lưới widget

enum GridSize: String, Codable, CaseIterable, Identifiable {
    case auto
    case twoByTwo = "2x2"
    case threeByThree = "3x3"
    case fourByFour = "4x4"
    case threeBySeven = "3x7"
    case sixBySix = "6x6"

    var id: String { rawValue }

    func columns(for family: WidgetFamily) -> Int {
        let raw: Int
        switch self {
        case .auto: raw = family == .systemSmall ? 3 : 6
        case .twoByTwo: raw = 2
        case .threeByThree, .threeBySeven: raw = 3
        case .sixBySix: raw = 6
        case .fourByFour: raw = 4
        }
        // Widget nhỏ tối đa 3 cột để ô còn bấm được;
        // màn hình khóa: chữ nhật 4 cột, tròn 2 cột
        switch family {
        case .systemSmall: return min(raw, 3)
        case .accessoryRectangular: return 4
        case .accessoryCircular: return 2
        default: return raw
        }
    }

    func rows(for family: WidgetFamily) -> Int {
        let raw: Int
        switch self {
        case .auto:
            switch family {
            case .systemSmall, .systemMedium: raw = 3
            default: raw = 6
            }
        case .twoByTwo: raw = 2
        case .threeByThree: raw = 3
        case .fourByFour: raw = 4
        case .threeBySeven: raw = 7
        case .sixBySix: raw = 6
        }
        // 3x7 chỉ hợp widget lớn; nhỏ/vừa bị kẹp số hàng
        switch family {
        case .systemSmall: return min(raw, 3)
        case .systemMedium: return min(raw, 4)
        case .accessoryRectangular, .accessoryCircular: return 2
        default: return raw
        }
    }

    func capacity(for family: WidgetFamily) -> Int {
        columns(for: family) * rows(for: family)
    }
}

// MARK: - Kiểu thư mục

enum FolderIconKind: String, Codable, CaseIterable {
    case sfSymbol, emoji, gradient, customImage
}

enum FolderBackgroundStyle: String, Codable, CaseIterable {
    case gradient, solid, transparent
}

enum CornerStyle: String, Codable, CaseIterable {
    case rounded, squircle, circle, sharp

    func radius(for size: CGFloat) -> CGFloat {
        switch self {
        case .rounded: return size * 0.24
        case .squircle: return size * 0.34
        case .circle: return size / 2
        case .sharp: return 2
        }
    }
}

struct FolderStyle: Codable, Hashable {
    var iconKind: FolderIconKind = .sfSymbol
    var symbolName: String = "square.grid.3x3.fill"
    var emoji: String = "📁"
    var colorHex1: String = "#5B5BD6"
    var colorHex2: String = "#1C1C1E"
    var customImageFileName: String?
    var cornerStyle: CornerStyle = .rounded
    /// Nền widget trong suốt (chỉ hiện các ô app).
    var transparent: Bool = false
    var backgroundStyle: FolderBackgroundStyle = .transparent
    /// Tỉ lệ cỡ icon trong ô widget (0.7 - 1.0).
    var iconScale: Double = 1.0
    /// Hiện tên app dưới icon trong widget.
    var showNames: Bool = false
    /// Độ sáng nền (-0.5...0.5), độ mờ đục (0...1).
    var brightness: Double = 0
    var opacity: Double = 1.0
    var darkenInDarkMode: Bool = false
    /// Trong suốt hoàn toàn hay mờ đục (frosted).
    var frostedTransparent: Bool = false
    /// Giao diện biểu tượng: default/light/dark.
    var iconAppearance: String = "default"

    var color1: Color { Color(hex: colorHex1) }
    var color2: Color { Color(hex: colorHex2) }
    var gradient: LinearGradient {
        LinearGradient(colors: [color1, color2],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case iconKind, symbolName, emoji, colorHex1, colorHex2
        case customImageFileName, cornerStyle, transparent
        case backgroundStyle, iconScale, showNames, brightness, opacity, darkenInDarkMode, frostedTransparent, iconAppearance
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        iconKind = (try? c.decodeIfPresent(FolderIconKind.self, forKey: .iconKind)) ?? .sfSymbol
        symbolName = try c.decodeIfPresent(String.self, forKey: .symbolName) ?? "square.grid.3x3.fill"
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "📁"
        colorHex1 = try c.decodeIfPresent(String.self, forKey: .colorHex1) ?? "#5B5BD6"
        colorHex2 = try c.decodeIfPresent(String.self, forKey: .colorHex2) ?? "#1C1C1E"
        customImageFileName = try c.decodeIfPresent(String.self, forKey: .customImageFileName)
        cornerStyle = (try? c.decodeIfPresent(CornerStyle.self, forKey: .cornerStyle)) ?? .rounded
        transparent = try c.decodeIfPresent(Bool.self, forKey: .transparent) ?? false
        backgroundStyle = (try? c.decodeIfPresent(FolderBackgroundStyle.self, forKey: .backgroundStyle))
            ?? (transparent ? .transparent : .gradient)
        iconScale = min(max(try c.decodeIfPresent(Double.self, forKey: .iconScale) ?? 1.0, 0.7), 1.0)
        showNames = try c.decodeIfPresent(Bool.self, forKey: .showNames) ?? false
        brightness = try c.decodeIfPresent(Double.self, forKey: .brightness) ?? 0
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? 1.0
        darkenInDarkMode = try c.decodeIfPresent(Bool.self, forKey: .darkenInDarkMode) ?? false
        frostedTransparent = try c.decodeIfPresent(Bool.self, forKey: .frostedTransparent) ?? false
        iconAppearance = try c.decodeIfPresent(String.self, forKey: .iconAppearance) ?? "default"
    }
}

// MARK: - App đích

struct AppItem: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    /// URL scheme mở app, vd "instagram://". Rỗng thì mở trang App Store.
    var urlScheme: String
    var bundleID: String?
    var trackID: Int?
    var appStoreURL: String?
    /// Tên file PNG icon đã cache trong App Group container (thư mục Icons/).
    var iconFileName: String?
    /// URL artwork để tải icon khi chưa cache.
    var artworkURL: String?
    /// SF Symbol dự phòng khi chưa có icon thật.
    var symbol: String
    var colorHex: String
    /// Ô trống giữ chỗ trong lưới widget.
    var isSpacer: Bool = false

    init(id: String = UUID().uuidString,
         name: String,
         urlScheme: String,
         bundleID: String? = nil,
         trackID: Int? = nil,
         appStoreURL: String? = nil,
         iconFileName: String? = nil,
         artworkURL: String? = nil,
         symbol: String = "",
         colorHex: String = "#5B5BD6") {
        self.id = id
        self.name = name
        self.urlScheme = AppItem.normalizedScheme(urlScheme)
        self.bundleID = bundleID
        self.trackID = trackID
        self.appStoreURL = appStoreURL
        self.iconFileName = iconFileName
        self.artworkURL = artworkURL
        self.symbol = symbol
        self.colorHex = colorHex
    }

    /// "instagram" -> "instagram://", cắt khoảng trắng thừa.
    static func normalizedScheme(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.contains(":") { return trimmed }
        return trimmed + "://"
    }

    /// Scheme có hợp lệ để mở không (có tiền tố scheme đúng dạng).
    var hasValidScheme: Bool {
        let scheme = AppItem.normalizedScheme(urlScheme)
        guard let colon = scheme.firstIndex(of: ":") else { return false }
        let prefix = scheme[..<colon]
        return !prefix.isEmpty && prefix.allSatisfy {
            $0.isLetter || $0.isNumber || $0 == "+" || $0 == "-" || $0 == "."
        } && prefix.first!.isLetter
    }

    /// Link chạm vào ô: ưu tiên scheme, không có scheme thì App Store.
    /// Lưu ý: WidgetKit Link không báo khi scheme mở thất bại, nên không
    /// thể tự fallback sau khi chạm — chỉ chọn đích đúng ngay từ đầu.
    /// Universal link của app phổ biến: mở thẳng app đích,
    /// không bị iOS hỏi "Mở trong ...?" như custom scheme.
    static let universalLinks: [String: String] = [
        "instagram": "https://www.instagram.com/",
        "fb": "https://www.facebook.com/",
        "fb-messenger": "https://m.me/",
        "youtube": "https://www.youtube.com/",
        "snssdk1233": "https://www.tiktok.com/",
        "tg": "https://t.me/",
        "whatsapp": "https://wa.me/",
        "spotify": "https://open.spotify.com/",
        "twitter": "https://x.com/",
        "barcelona": "https://www.threads.net/",
        "googlegmail": "https://mail.google.com/",
        "comgooglemaps": "https://maps.google.com/",
        "discord": "https://discord.com/app",
        "github": "https://github.com/",
        "chatgpt": "https://chatgpt.com/",
        "shopee": "https://shopee.vn/",
        "zalo": "https://zalo.me/",
        "linkedin": "https://www.linkedin.com/",
        "pinterest": "https://www.pinterest.com/",
        "reddit": "https://www.reddit.com/",
        "twitch": "https://www.twitch.tv/",
        "netflix": "https://www.netflix.com/",
        "zoomus": "https://zoom.us/",
        "ms-outlook": "https://outlook.live.com/",
        "googledrive": "https://drive.google.com/",
        "googlephotos": "https://photos.google.com/",
        "youtube-music": "https://music.youtube.com/",
        "lazada": "https://www.lazada.vn/",
        "tiki": "https://tiki.vn/",
        "grab": "https://www.grab.com/vn/",
        "be": "https://be.com.vn/",
        "momo": "https://momo.vn/",
        "zalopay": "https://zalopay.vn/",
        "vnpay": "https://vnpay.vn/",
        "notion": "https://www.notion.so/",
        "figma": "https://www.figma.com/",
        "canva": "https://www.canva.com/",
        "dropbox": "https://www.dropbox.com/",
        "evernote": "https://www.evernote.com/",
        "trello": "https://trello.com/",
        "slack": "https://slack.com/",
        "viber": "https://www.viber.com/",
        "skype": "https://www.skype.com/",
        "weixin": "https://www.wechat.com/",
        "kakaotalk": "https://www.kakaocorp.com/",
        "line": "https://line.me/",
        "signal": "https://signal.org/",
    ]

    var url: URL? {
        let schemeName = urlScheme.split(separator: ":").first.map(String.init) ?? ""
        if let universal = AppItem.universalLinks[schemeName],
           let u = URL(string: universal) { return u }
        if hasValidScheme, let u = URL(string: AppItem.normalizedScheme(urlScheme)) { return u }
        if let appStoreURL { return URL(string: appStoreURL) }
        return nil
    }

    var color: Color { Color(hex: colorHex) }
    /// URL để đặt vào Link của widget: đi qua app chính rồi
    /// app chính mở scheme đích (widget không mở thẳng app khác).
    var launchURL: URL? {
        guard let target = url else { return nil }
        var components = URLComponents()
        components.scheme = "eldfolder"
        components.host = "launch"
        components.queryItems = [URLQueryItem(name: "target", value: target.absoluteString)]
        return components.url
    }

    var initial: String {
        String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, urlScheme, urlString, bundleID, trackID, appStoreURL
        case iconFileName, artworkURL, symbol, colorHex, isSpacer
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "App"
        // v1 dùng khóa "urlString"
        urlScheme = try c.decodeIfPresent(String.self, forKey: .urlScheme)
            ?? c.decodeIfPresent(String.self, forKey: .urlString) ?? ""
        bundleID = try c.decodeIfPresent(String.self, forKey: .bundleID)
        trackID = try c.decodeIfPresent(Int.self, forKey: .trackID)
        appStoreURL = try c.decodeIfPresent(String.self, forKey: .appStoreURL)
        iconFileName = try c.decodeIfPresent(String.self, forKey: .iconFileName)
        artworkURL = try c.decodeIfPresent(String.self, forKey: .artworkURL)
        symbol = try c.decodeIfPresent(String.self, forKey: .symbol) ?? ""
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#5B5BD6"
        isSpacer = try c.decodeIfPresent(Bool.self, forKey: .isSpacer) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(urlScheme, forKey: .urlScheme)
        try c.encodeIfPresent(bundleID, forKey: .bundleID)
        try c.encodeIfPresent(trackID, forKey: .trackID)
        try c.encodeIfPresent(appStoreURL, forKey: .appStoreURL)
        try c.encodeIfPresent(iconFileName, forKey: .iconFileName)
        try c.encodeIfPresent(artworkURL, forKey: .artworkURL)
        try c.encode(symbol, forKey: .symbol)
        try c.encode(colorHex, forKey: .colorHex)
        try c.encode(isSpacer, forKey: .isSpacer)
    }
}

// MARK: - Thư mục

struct Folder: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var apps: [AppItem]
    var style: FolderStyle
    var sortOrder: Int

    init(id: String = UUID().uuidString,
         name: String,
         apps: [AppItem] = [],
         style: FolderStyle = FolderStyle(),
         sortOrder: Int = 0) {
        self.id = id
        self.name = name
        self.apps = apps
        self.style = style
        self.sortOrder = sortOrder
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, apps, style, sortOrder, colorHex, transparent
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Folder"
        apps = try c.decodeIfPresent([AppItem].self, forKey: .apps) ?? []
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        if let style = try c.decodeIfPresent(FolderStyle.self, forKey: .style) {
            self.style = style
        } else {
            // Di trú từ v1: colorHex + transparent ở cấp thư mục
            var style = FolderStyle()
            if let hex = try c.decodeIfPresent(String.self, forKey: .colorHex) {
                style.colorHex1 = hex
                style.colorHex2 = hex
            }
            style.transparent = try c.decodeIfPresent(Bool.self, forKey: .transparent) ?? false
            self.style = style
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(apps, forKey: .apps)
        try c.encode(style, forKey: .style)
        try c.encode(sortOrder, forKey: .sortOrder)
    }

    static var sample: Folder {
        Folder(id: "default",
               name: "My Folder",
               apps: Array(AppCatalog.fallback.prefix(9)).map { entry in
                   var item = entry.makeAppItem()
                   item.id = "sample-" + entry.schemeName
                   return item
               })
    }
}

// MARK: - Cài đặt

struct AppSettings: Codable, Hashable {
    var defaultGridSize: GridSize = .auto
    var hapticsEnabled: Bool = true
    var lastScanDate: Date?

    init() {}

    private enum CodingKeys: String, CodingKey {
        case defaultGridSize, hapticsEnabled, lastScanDate
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        defaultGridSize = (try? c.decodeIfPresent(GridSize.self, forKey: .defaultGridSize)) ?? .auto
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        lastScanDate = try c.decodeIfPresent(Date.self, forKey: .lastScanDate)
    }
}

// MARK: - Màu hex

extension Color {
    init(hex: String) {
        var cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        if cleaned.count == 3 { // #RGB -> #RRGGBB
            cleaned = cleaned.map { "\($0)\($0)" }.joined()
        }
        if cleaned.count == 8 { // AARRGGBB -> bỏ alpha
            cleaned = String(cleaned.dropFirst(2))
        }
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int {
            Int((min(max(v, 0), 1) * 255).rounded())
        }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }
}
