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

    var id: String { rawValue }

    func columns(for family: WidgetFamily) -> Int {
        switch self {
        case .auto: return family == .systemSmall ? 3 : 6
        case .twoByTwo: return 2
        case .threeByThree, .threeBySeven: return 3
        case .fourByFour: return 4
        }
    }

    func rows(for family: WidgetFamily) -> Int {
        switch self {
        case .auto:
            switch family {
            case .systemSmall, .systemMedium: return 3
            default: return 6
            }
        case .twoByTwo: return 2
        case .threeByThree: return 3
        case .fourByFour: return 4
        case .threeBySeven: return 7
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
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        iconKind = try c.decodeIfPresent(FolderIconKind.self, forKey: .iconKind) ?? .sfSymbol
        symbolName = try c.decodeIfPresent(String.self, forKey: .symbolName) ?? "square.grid.3x3.fill"
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "📁"
        colorHex1 = try c.decodeIfPresent(String.self, forKey: .colorHex1) ?? "#5B5BD6"
        colorHex2 = try c.decodeIfPresent(String.self, forKey: .colorHex2) ?? "#1C1C1E"
        customImageFileName = try c.decodeIfPresent(String.self, forKey: .customImageFileName)
        cornerStyle = try c.decodeIfPresent(CornerStyle.self, forKey: .cornerStyle) ?? .rounded
        transparent = try c.decodeIfPresent(Bool.self, forKey: .transparent) ?? false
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
        self.urlScheme = urlScheme
        self.bundleID = bundleID
        self.trackID = trackID
        self.appStoreURL = appStoreURL
        self.iconFileName = iconFileName
        self.artworkURL = artworkURL
        self.symbol = symbol
        self.colorHex = colorHex
    }

    /// Link chạm vào ô: ưu tiên scheme, không có scheme thì App Store.
    /// Lưu ý: WidgetKit Link không báo khi scheme mở thất bại, nên không
    /// thể tự fallback sau khi chạm — chỉ chọn đích đúng ngay từ đầu.
    var url: URL? {
        if !urlScheme.isEmpty, let u = URL(string: urlScheme) { return u }
        if let appStoreURL { return URL(string: appStoreURL) }
        return nil
    }

    var color: Color { Color(hex: colorHex) }
    var initial: String {
        String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, urlScheme, urlString, bundleID, trackID, appStoreURL
        case iconFileName, artworkURL, symbol, colorHex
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
               apps: Array(AppCatalog.fallback.prefix(9)).map { $0.makeAppItem() })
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
        defaultGridSize = try c.decodeIfPresent(GridSize.self, forKey: .defaultGridSize) ?? .auto
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        lastScanDate = try c.decodeIfPresent(Date.self, forKey: .lastScanDate)
    }
}

// MARK: - Màu hex

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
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
        return String(format: "#%02X%02X%02X",
                      Int((r * 255).rounded()),
                      Int((g * 255).rounded()),
                      Int((b * 255).rounded()))
    }
}
