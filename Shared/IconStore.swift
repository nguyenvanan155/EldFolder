import Foundation
import ImageIO
import UIKit

/// Cache icon PNG trong App Group container để cả app chính và
/// widget đều đọc được. Icon app đích nằm ở `Icons/` (xóa cache
/// được), ảnh thư mục người dùng chọn nằm ở `FolderImages/`
/// (không bị xóa theo cache). Widget không tải mạng, chỉ render
/// file đã cache; app chính chịu trách nhiệm tải về.
enum IconStore {
    private static let baseURL: URL? = FolderStore.containerURL ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first

    static var directory: URL? { subdirectory("Icons") }
    static var folderImageDirectory: URL? { subdirectory("FolderImages") }

    private static func subdirectory(_ name: String) -> URL? {
        guard let base = baseURL else { return nil }
        let dir = base.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func directory(for fileName: String) -> URL? {
        fileName.hasPrefix("folder-") ? folderImageDirectory : directory
    }

    private static func safeName(_ fileName: String) -> String {
        URL(fileURLWithPath: fileName).lastPathComponent
    }

    private static let imageCache: NSCache<NSString,UIImage> = {
        let cache = NSCache<NSString,UIImage>()
        cache.countLimit = 56
        return cache
    }()

    // The same artwork index sits in both bundles, independent of the
    // installed app's launch ID and any App Group entitlement.
    private static let artworkIndex: [String:String] = {
        guard let url = Bundle.main.url(forResource:"ArtworkIndex",withExtension:"json",subdirectory:"BundledIcons"),
              let data = try? Data(contentsOf:url),
              let index = try? JSONDecoder().decode([String:String].self,from:data) else { return [:] }
        return index
    }()

    static func matchedStoreID(_ app: AppItem) -> String? {
        guard let resource = app.custom?.resource else { return nil }
        return artworkIndex[resource]
    }

    private static func catalogURL(_ identifier:String?) -> URL? {
        guard let bid = identifier, !bid.isEmpty, !bid.contains("/") else { return nil }
        return Bundle.main.url(forResource:bid,withExtension:"jpg",subdirectory:"BundledIcons")
            ?? Bundle.main.url(forResource:bid,withExtension:"png",subdirectory:"BundledIcons")
    }

    static func bundledURL(_ app: AppItem) -> URL? {
        catalogURL(app.artID) ?? catalogURL(matchedStoreID(app))
    }

    private static func backupURL(_ app:AppItem) -> URL? {
        guard let resource = app.custom?.resource, resource.hasPrefix("seed-"),
              resource.dropFirst(5).allSatisfy(\.isNumber) else { return nil }
        return catalogURL(resource)
    }

    private static func cached(_ url:URL?) -> UIImage? {
        guard let url else { return nil }
        let key = url.absoluteString as NSString
        if let image = imageCache.object(forKey:key) { return image }
        guard let image = thumbnail(url) else { return nil }
        imageCache.setObject(image,forKey:key)
        return image
    }

    private static let unavailable = NSCache<NSString,NSDate>()
    private static func systemImage(_ app:AppItem) -> UIImage? {
        guard let bid = app.artID, bid.hasPrefix("com.apple."), Thread.isMainThread else { return nil }
        let key = ("system:" + bid) as NSString
        if let image = imageCache.object(forKey:key) { return image }
        if let recent = unavailable.object(forKey:key), recent.timeIntervalSinceNow > -300 { return nil }
        guard let image = FXSystemIcon(bid) else {
            unavailable.setObject(NSDate(),forKey:key)
            return nil
        }
        imageCache.setObject(image,forKey:key)
        return image
    }

    static func original(_ app:AppItem) -> (image:UIImage?, source:String) {
        if let system = systemImage(app) { return (system,"iOS trên máy") }
        if let image = cached(bundledURL(app)) {
            return (image,app.artID == "local.folderx.direct" ? "FolderX" : "App Store")
        }
        if let image = loadImage(fileName:app.iconFileName) { return (image,"Ảnh đã lưu") }
        if let image = cached(backupURL(app)) { return (image,"Dự phòng từ video") }
        return (nil,"Biểu tượng mặc định")
    }

    static func hasBundled(_ app: AppItem) -> Bool {
        bundledURL(app) != nil || (backupURL(app) != nil && app.artworkURL == nil)
    }

    static func fileExists(fileName: String?) -> Bool {
        guard let fileName, let dir = directory(for: fileName) else { return false }
        return FileManager.default.fileExists(
            atPath: dir.appendingPathComponent(safeName(fileName)).path)
    }

    /// Đọc icon dạng thumbnail tối đa ~180px để widget không
    /// giải mã bitmap 512px cho từng ô (giới hạn bộ nhớ extension).
    static func loadImage(fileName: String?) -> UIImage? {
        guard let fileName, let dir = directory(for: fileName) else { return nil }
        let name = safeName(fileName)
        if let cached = imageCache.object(forKey: name as NSString) {
            return cached
        }
        let url = dir.appendingPathComponent(name)
        guard let image = thumbnail(url) else { return nil }
        imageCache.setObject(image, forKey: name as NSString)
        return image
    }

    private static func thumbnail(_ url:URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 216,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        return UIImage(cgImage:cg)
    }

    @discardableResult
    static func save(data: Data, fileName: String) -> String? {
        let name = safeName(fileName)
        guard let dir = directory(for: name) else { return nil }
        do {
            try data.write(to: dir.appendingPathComponent(name),
                           options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            imageCache.removeObject(forKey: name as NSString)
            return name
        } catch {
            return nil
        }
    }

    @discardableResult
    static func save(image: UIImage, fileName: String) -> String? {
        guard let data = image.pngData() else { return nil }
        return save(data: data, fileName: fileName)
    }

    /// Sao chép file icon sang tên mới (khi nhân bản thư mục),
    /// để hai thư mục không dùng chung một file.
    @discardableResult
    static func copyIcon(from sourceName: String?, to newName: String) -> String? {
        guard let sourceName, let sourceDir = directory(for: sourceName),
              let destDir = directory(for: newName) else { return nil }
        let source = sourceDir.appendingPathComponent(safeName(sourceName))
        let dest = destDir.appendingPathComponent(safeName(newName))
        try? FileManager.default.removeItem(at: dest)
        do {
            try FileManager.default.copyItem(at: source, to: dest)
            return safeName(newName)
        } catch {
            return nil
        }
    }

    /// Chỉ xóa cache icon app đích, giữ ảnh thư mục người dùng chọn.
    static func clearAll() {
        guard let dir = directory else { return }
        try? FileManager.default.removeItem(at: dir)
        imageCache.removeAllObjects()
        unavailable.removeAllObjects()
    }

    static func cacheSizeBytes() -> Int64 {
        guard let dir = directory,
              let files = try? FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        return files.reduce(0) { sum, url in
            sum + Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
    }

    // MARK: Tải icon

    private static func failureKey(for app: AppItem) -> String {
        "iconFetchFailed.\(app.artID ?? app.id)"
    }

    /// Tải icon cho một app: ưu tiên artworkURL sẵn có, sau đó tra
    /// iTunes Lookup theo bundleID/trackID (kèm country của máy).
    /// Icon được thu nhỏ ~180px trước khi cache. Thất bại thì
    /// ghi nhớ 7 ngày, không thử lại mỗi lần mở app.
    static func fetchIcon(for app: AppItem) async -> String? {
        let fileName = "app-\(app.id).png"
        if fileExists(fileName: fileName) { return fileName }

        let defaults = FolderStore.defaults
        if let failedAt = defaults.object(forKey: failureKey(for: app)) as? Date,
           Date().timeIntervalSince(failedAt) < 600 {
            return nil
        }

        var artwork: String? = app.artworkURL
        if artwork == nil {
            artwork = await lookupArtwork(bundleID: app.artID, trackID: app.trackID)
        }
        guard let artwork, let url = URL(string: artwork),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              data.count < 4_000_000,
              let image = UIImage(data: data) else {
            defaults.set(Date(), forKey: failureKey(for: app))
            return nil
        }
        let thumbnail = image.resized(maxDimension: 180)
        guard let saved = save(image: thumbnail, fileName: fileName) else { return nil }
        defaults.removeObject(forKey: failureKey(for: app))
        return saved
    }

    private struct LookupResponse: Decodable {
        struct Result: Decodable {
            let artworkUrl512: String?
            let artworkUrl100: String?
        }
        let results: [Result]
    }

    static func lookupArtwork(bundleID: String?, trackID: Int?) async -> String? {
        var components = URLComponents(string: "https://itunes.apple.com/lookup")
        var items: [URLQueryItem] = []
        if let bundleID {
            items.append(URLQueryItem(name: "bundleId", value: bundleID))
        } else if let trackID {
            items.append(URLQueryItem(name: "id", value: String(trackID)))
        } else {
            return nil
        }
        if let region = Locale.current.region?.identifier {
            items.append(URLQueryItem(name: "country", value: region))
        }
        components?.queryItems = items
        guard let url = components?.url,
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(LookupResponse.self, from: data),
              let first = decoded.results.first else { return nil }
        return first.artworkUrl512 ?? first.artworkUrl100
    }
}

extension UIImage {
    /// Thu nhỏ giữ tỉ lệ, cạnh dài nhất không quá maxDimension (point).
    func resized(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return self }
        let scaleFactor = maxDimension / longest
        let target = CGSize(width: size.width * scaleFactor,
                            height: size.height * scaleFactor)
        return UIGraphicsImageRenderer(size: target).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Cắt vuông ở giữa (cho ảnh thư mục / icon chọn từ Photos).
    /// Chuẩn hóa hướng EXIF trước khi cắt để ảnh chụp dọc không bị xoay.
    func centerCroppedSquare(maxDimension: CGFloat = 512) -> UIImage {
        let normalized = UIGraphicsImageRenderer(size: size).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
        let side = min(normalized.size.width, normalized.size.height)
        let origin = CGPoint(x: (normalized.size.width - side) / 2,
                             y: (normalized.size.height - side) / 2)
        let rect = CGRect(origin: origin, size: CGSize(width: side, height: side))
        guard let cg = normalized.cgImage?.cropping(to: rect) else { return normalized }
        return UIImage(cgImage: cg).resized(maxDimension: maxDimension)
    }
}
