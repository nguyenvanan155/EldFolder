import Foundation
import UIKit

/// Cache icon PNG trong App Group container (thư mục Icons/) để
/// cả app chính và widget đều đọc được. Widget không tải mạng,
/// chỉ render file đã cache; app chính chịu trách nhiệm tải về.
enum IconStore {
    static var directory: URL? {
        guard let base = FolderStore.containerURL else { return nil }
        let dir = base.appendingPathComponent("Icons", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func loadImage(fileName: String?) -> UIImage? {
        guard let fileName, let dir = directory else { return nil }
        return UIImage(contentsOfFile: dir.appendingPathComponent(fileName).path)
    }

    @discardableResult
    static func save(data: Data, fileName: String) -> String? {
        guard let dir = directory else { return nil }
        do {
            try data.write(to: dir.appendingPathComponent(fileName), options: .atomic)
            return fileName
        } catch {
            return nil
        }
    }

    @discardableResult
    static func save(image: UIImage, fileName: String) -> String? {
        guard let data = image.pngData() else { return nil }
        return save(data: data, fileName: fileName)
    }

    static func clearAll() {
        guard let dir = directory else { return }
        try? FileManager.default.removeItem(at: dir)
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

    /// Tải icon cho một app: ưu tiên artworkURL sẵn có, sau đó tra
    /// iTunes Lookup theo bundleID/trackID. Trả về tên file đã cache.
    static func fetchIcon(for app: AppItem) async -> String? {
        let fileName = "app-\(app.id).png"
        if loadImage(fileName: fileName) != nil { return fileName }

        var artwork: String? = app.artworkURL
        if artwork == nil {
            artwork = await lookupArtwork(bundleID: app.bundleID, trackID: app.trackID)
        }
        guard let artwork, let url = URL(string: artwork) else { return nil }
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              UIImage(data: data) != nil else { return nil }
        return save(data: data, fileName: fileName)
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
        if let bundleID {
            components?.queryItems = [URLQueryItem(name: "bundleId", value: bundleID)]
        } else if let trackID {
            components?.queryItems = [URLQueryItem(name: "id", value: String(trackID))]
        } else {
            return nil
        }
        guard let url = components?.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let decoded = try? JSONDecoder().decode(LookupResponse.self, from: data),
              let first = decoded.results.first else { return nil }
        return first.artworkUrl512 ?? first.artworkUrl100
    }
}

extension UIImage {
    /// Cắt vuông ở giữa (cho ảnh thư mục / icon chọn từ Photos).
    func centerCroppedSquare(maxDimension: CGFloat = 512) -> UIImage {
        let side = min(size.width, size.height)
        let origin = CGPoint(x: (size.width - side) / 2, y: (size.height - side) / 2)
        let rect = CGRect(origin: origin, size: CGSize(width: side, height: side))
        guard let cg = cgImage?.cropping(to: rect.applying(
            CGAffineTransform(scaleX: scale, y: scale))) else { return self }
        let cropped = UIImage(cgImage: cg, scale: scale, orientation: imageOrientation)
        if side <= maxDimension { return cropped }
        let target = CGSize(width: maxDimension, height: maxDimension)
        return UIGraphicsImageRenderer(size: target).image { _ in
            cropped.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
