import Foundation

// Optional local resources added to the unsigned package before signing.
// Both targets use the same IDs. No user data is required by the build.
enum Personal {
    static let items: [AppItem] = {
        guard let url = Bundle.main.url(forResource:"Personal",withExtension:"json",subdirectory:"BundledIcons"),
              let data = try? Data(contentsOf:url),
              let decoded = try? JSONDecoder().decode([AppItem].self,from:data) else { return [] }
        return decoded
    }()
    static let folderID = "personal-library"
    static var folder: Folder {
        var result = Folder(id:folderID,name:"iPhone của tôi",apps:items)
        result.style.design.glass = true
        return result
    }
    static var initial: Folder? {
        guard !items.isEmpty else { return nil }
        var result = folder
        if let url = Bundle.main.url(forResource:"InitialOrder",withExtension:"json",subdirectory:"BundledIcons"),
           let data = try? Data(contentsOf:url),
           let order = try? JSONDecoder().decode([Int].self,from:data),
           !order.isEmpty, order.allSatisfy({items.indices.contains($0)}) {
            result.apps = order.map { items[$0] }
        }
        return result
    }
    static func pane(_ source:Folder, page:Int, lower:Bool) -> Folder {
        let upperGrid = source.style.design.grid(2)
        let lowerGrid = source.style.design.grid(1)
        let upper = upperGrid.rows * upperGrid.columns
        let bottom = lowerGrid.rows * lowerGrid.columns
        let start = max(0,page) * (upper + bottom) + (lower ? upper : 0)
        var result = source
        result.apps = Array(source.apps.dropFirst(start).prefix(lower ? bottom : upper))
        if result.style.design.followScreen == true {
            result.style.design.wallpaperSlot = lower ? 1 : 0
        }
        return result
    }
}
extension AppItem {
    var needsTarget:Bool { !useBundle(bundleID,method:openingMethod) && launchRoute == nil }
}
