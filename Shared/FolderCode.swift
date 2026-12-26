import Foundation

// A self-contained snapshot when the signer cannot grant App Groups.
// The order in Catalog.json is part of the FX2 format. Only append entries.
struct FolderCode: Codable {
    let id: String
    let apps: [Int]
    let overflow: Bool
    var methods: [String:OpeningMethod]? = nil
    let extras: [AppItem]
    let style: FolderStyle?

    static func encode(_ folder: Folder) -> String? {
        var extras = [AppItem]()
        let ids = folder.apps.prefix(49).map { item -> Int in
            if item.isSpacer { return 0 }
            if let i = AppCatalog.all.firstIndex(where: {
                $0.urlScheme == item.urlScheme && $0.name == item.name && $0.bundleID == item.bundleID
            }) { return i + 1 }
            extras.append(item)
            return -extras.count
        }
        var value = Self(id: folder.id, apps: ids, overflow: folder.apps.count > 49, extras: extras,
                         style: folder.style == FolderStyle() ? nil : folder.style)
        for (i, app) in folder.apps.prefix(49).enumerated() where app.openingMethod != .auto {
            if value.methods == nil { value.methods = [:] }
            value.methods?[String(i)] = app.openingMethod
        }
        guard let bytes = try? JSONEncoder().encode(value),
              let packed = try? (bytes as NSData).compressed(using: .zlib) else { return nil }
        return "FX2-" + (packed as Data).base64EncodedString()
    }

    static func decode(_ raw: String) -> Folder? {
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.hasPrefix("FX2-"), code.count <= 10000,
              let bytes = Data(base64Encoded: String(code.dropFirst(4))),
              let data = try? (bytes as NSData).decompressed(using: .zlib),
              data.length < 200000, let value = try? JSONDecoder().decode(Self.self, from: data as Data),
              value.apps.count <= 49 else { return nil }
        var items = [AppItem]()
        for (pos, key) in value.apps.enumerated() {
            var item: AppItem
            if key == 0 {
                item = AppItem(name: "", urlScheme: "")
                item.isSpacer = true
            } else if key > 0 && key <= AppCatalog.all.count {
                item = AppCatalog.all[key-1].makeAppItem()
            } else if key < 0 && key >= -value.extras.count {
                item = value.extras[-key-1]
            } else { return nil }
            item.openingMethod = value.methods?[String(pos)] ?? item.openingMethod
            if key > 0 { item.id = "fx-\(pos)-\(key)-\(item.trackID ?? 0)" }
            items.append(item)
        }
        return Folder(id: value.id, name: "FolderX", apps: items, style: value.style ?? FolderStyle(), sortOrder: value.overflow ? -1 : 0)
    }
}
