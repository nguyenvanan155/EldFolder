import Foundation
@main enum Check {
    static func main() {
        for (scheme,url) in LaunchRoute.associated {
            let raw = scheme + "://"
            let a = LaunchRoute.resolve(raw,.auto)!
            let b = LaunchRoute.resolve(raw,.link)!
            let c = LaunchRoute.resolve(raw,.scheme)!
            precondition(a.method == .intent && a.url.absoluteString == url && a.url.scheme == "https")
            precondition(b.method == .link && b.url == a.url)
            precondition(c.method == .scheme && c.url.absoluteString == raw)
        }
        precondition(LaunchRoute.resolve("fb://profile/123",.auto)?.url.absoluteString == "fb://profile/123")
        precondition(LaunchRoute.resolve("eldfolder://launch",.auto) == nil)
        precondition(LaunchRoute.resolve("https://example.org/path",.auto)?.method == .link)
        precondition(useBundle("com.facebook.Facebook",method:.auto))
        precondition(useBundle("com.burbn.instagram",method:.backgroundBundle))
        precondition(!useBundle("com.facebook.Messenger",method:.scheme))
        precondition(!useBundle("fb://",method:.widgetBundle))
        precondition(!useBundle("com..test",method:.auto))
        precondition(!useBundle(nil,method:.auto))
        print("Route tests OK", LaunchRoute.associated.count)
    }
}
