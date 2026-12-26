import Foundation

/// Một dòng trong danh mục app đóng gói sẵn (Catalog.json ở app chính).
struct CatalogEntry: Codable, Identifiable, Hashable {
    var name: String
    var urlScheme: String
    var bundleID: String?
    var trackID: Int?
    var symbol: String
    var colorHex: String

    // scheme+tên là duy nhất trong danh mục; bundleID có thể trùng/sai
    var id: String { urlScheme + name }

    /// Scheme thuần ("instagram") để đối chiếu LSApplicationQueriesSchemes.
    var schemeName: String {
        urlScheme.components(separatedBy: "://").first?
            .components(separatedBy: ":").first ?? ""
    }

    func makeAppItem() -> AppItem {
        AppItem(name: name,
                urlScheme: urlScheme,
                bundleID: bundleID,
                trackID: trackID,
                symbol: symbol,
                colorHex: colorHex)
    }
}

/// Danh mục app phổ biến kèm URL scheme.
///
/// Giới hạn cứng của iOS: LSApplicationQueriesSchemes tối đa 50 scheme,
/// nên canOpenURL chỉ kiểm tra "đã cài chưa" đáng tin cho 50 app đầu
/// danh mục (xếp theo độ phổ biến). Các app còn lại hiện trạng thái
/// "không rõ" — vẫn thêm được, chạm vào ô mà app chưa cài thì không
/// có gì xảy ra. Không có API công khai nào liệt kê app đã cài.
private struct LossyEntry: Decodable {
    let entry: CatalogEntry?
    init(from decoder: Decoder) throws {
        entry = try? CatalogEntry(from: decoder)
    }
}

enum AppCatalog {
    static let all: [CatalogEntry] = load()

    private static func load() -> [CatalogEntry] {
        guard let url = Bundle.main.url(forResource: "Catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([LossyEntry].self, from: data) else {
            return fallback
        }
        // Decode lossy: một entry hỏng không làm mất cả danh mục
        let entries = decoded.compactMap(\.entry)
        return entries.isEmpty ? fallback : entries
    }

    static func entry(bundleID: String?) -> CatalogEntry? {
        guard let bundleID else { return nil }
        return all.first { $0.bundleID == bundleID }
    }

    /// Dùng khi Catalog.json không có trong bundle (vd widget extension).
    static let fallback: [CatalogEntry] = [
        .init(name: "Facebook", urlScheme: "fb://", bundleID: "com.facebook.Facebook", trackID: 284882215, symbol: "f.circle.fill", colorHex: "#1877F2"),
        .init(name: "Messenger", urlScheme: "fb-messenger://", bundleID: "com.facebook.Messenger", trackID: 454638411, symbol: "message.fill", colorHex: "#A033FF"),
        .init(name: "Instagram", urlScheme: "instagram://", bundleID: "com.burbn.instagram", trackID: 389801252, symbol: "camera.fill", colorHex: "#E1306C"),
        .init(name: "TikTok", urlScheme: "snssdk1233://", bundleID: "com.zhiliaoapp.musically", trackID: 835599320, symbol: "music.note", colorHex: "#000000"),
        .init(name: "YouTube", urlScheme: "youtube://", bundleID: "com.google.ios.youtube", trackID: 544007664, symbol: "play.rectangle.fill", colorHex: "#FF0000"),
        .init(name: "Zalo", urlScheme: "zalo://", bundleID: nil, trackID: nil, symbol: "bubble.left.fill", colorHex: "#0068FF"),
        .init(name: "Telegram", urlScheme: "tg://", bundleID: "ph.telegra.Telegraph", trackID: 686449807, symbol: "paperplane.fill", colorHex: "#229ED9"),
        .init(name: "WhatsApp", urlScheme: "whatsapp://", bundleID: "net.whatsapp.WhatsApp", trackID: 310633997, symbol: "phone.fill", colorHex: "#25D366"),
        .init(name: "Shopee", urlScheme: "shopee://", bundleID: nil, trackID: nil, symbol: "bag.fill", colorHex: "#EE4D2D"),
    ]
}
