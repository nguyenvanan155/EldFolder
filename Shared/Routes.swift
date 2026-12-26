import Foundation

enum OpeningMethod: String, Codable, CaseIterable {
    case auto, intent, link, scheme, widgetBundle, backgroundBundle
    var title: String {
        switch self {
        case .auto: return "Tự động"
        case .widgetBundle: return "D · Widget"
        case .backgroundBundle: return "E · Chạy nền"
        case .intent: return "A · Nút HTTPS"
        case .link: return "B · Liên kết HTTPS"
        case .scheme: return "C · URL của app"
        }
    }
}

struct LaunchRoute {
    let method: OpeningMethod
    let url: URL

    // The app-site associations cover these paths. The installed app, iOS
    // settings, and the surface launching the link still decide its behavior.
    static let associated: [String:String] = [
        "fb":"https://www.facebook.com/", "instagram":"https://www.instagram.com/",
        "fb-messenger":"https://m.me/", "youtube":"https://www.youtube.com/",
        "snssdk1233":"https://www.tiktok.com/", "zalo":"https://zalo.me/",
        "tg":"https://t.me/", "whatsapp":"https://wa.me/", "shopee":"https://shopee.vn/",
        "spotify":"https://open.spotify.com/home", "comgooglemaps":"https://www.google.com/maps",
        "barcelona":"https://www.threads.com/", "twitter":"https://x.com/",
        "snapchat":"https://www.snapchat.com/", "discord":"https://discord.com/app",
        "capcut":"https://www.capcut.com/", "lazada":"https://www.lazada.vn/",
        "notion":"https://www.notion.so/", "reddit":"https://www.reddit.com/",
        "linkedin":"https://www.linkedin.com/", "twitch":"https://www.twitch.tv/",
        "amazon":"https://www.amazon.com/"
    ]

    static func resolve(_ target: String, _ requested: OpeningMethod) -> Self? {
        guard let raw = URL(string:target), let scheme = raw.scheme?.lowercased(),
              !["file","data","javascript","eldfolder","about","blob"].contains(scheme)
        else { return nil }
        if scheme == "http" || scheme == "https" {
            guard raw.host?.isEmpty == false, raw.user == nil, raw.password == nil else { return nil }
            return Self(method: requested == .intent && scheme == "https" ? .intent : .link, url:raw)
        }
        // Preserve a manually supplied deep path, query or fragment.
        if requested != .scheme, target.lowercased() == scheme + "://",
           let value = associated[scheme], let https = URL(string:value) {
            return Self(method:requested == .link ? .link : .intent,url:https)
        }
        return Self(method:.scheme,url:raw)
    }
}

func validBundle(_ id:String) -> Bool {
    let parts = id.split(separator:".",omittingEmptySubsequences:false)
    return id.utf8.count <= 255 && parts.count > 1 &&
        parts.allSatisfy { !$0.isEmpty && $0.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") } }
}

func useBundle(_ id: String?, method: OpeningMethod) -> Bool {
    guard let id, validBundle(id) else { return false }
    return method == .auto || method == .widgetBundle || method == .backgroundBundle
}
