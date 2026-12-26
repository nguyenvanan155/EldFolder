import AppIntents
import Foundation

// Keep a stable identifier. WidgetKit can resolve it again after an edit.
// The entity carries the layout across the process boundary for signers
// without a shared container. Never embed a user's URLs in the identifier.
struct FolderEntity: AppEntity {
    var id: String
    @Property(title: "Tên") var name: String
    @Property(title: "Số ứng dụng") var appsCount: Int
    @Property(title: "Bố cục widget") var snapshot: String?

    static let codeID = "fx:manual"
    static let pagePrefix = "fx:page:"
    static let folderPrefix = "fx:folder:"
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Thư mục"
    static var defaultQuery = FolderQuery()

    init(id:String, name:String, count:Int, snapshot:String? = nil) {
        self.id = id
        self.name = name
        self.appsCount = count
        self.snapshot = snapshot
    }

    var displayRepresentation: DisplayRepresentation {
        if id == Self.codeID {
            return DisplayRepresentation(title:"\(name)",subtitle:"Dán mã FX2 từ FolderX")
        }
        if id.hasPrefix(Self.pagePrefix) {
            return DisplayRepresentation(title:"\(name)",subtitle:"Bố cục gốc · Lớn trên, vừa dưới")
        }
        return DisplayRepresentation(title:"\(name)",subtitle:"\(appsCount) ứng dụng")
    }

    var folderID: String {
        id.hasPrefix(Self.folderPrefix) ? String(id.dropFirst(Self.folderPrefix.count)) : id
    }
}

struct FolderQuery: EntityQuery {
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    static func choices() -> [Folder] {
        var folders = FolderStore.load()
        // Before first launch, or when running in a separate widget sandbox.
        if !FolderStore.hasSavedFolders, let initial = Personal.initial {
            folders.insert(initial, at:0)
        }
        return folders
    }

    private func entity(_ folder:Folder, keeping id:String? = nil) -> FolderEntity {
        FolderEntity(id:id ?? FolderEntity.folderPrefix + folder.id,
                     name:folder.name,count:folder.apps.filter { !$0.isSpacer }.count,
                     snapshot:FolderCode.encode(folder))
    }

    private var modes: [FolderEntity] {
        var values = [FolderEntity(id:FolderEntity.codeID,name:"Dùng mã đã dán",count:0)]
        let pages = (Personal.items.count + 53)/54
        for page in 0..<pages {
            values.append(FolderEntity(id:FolderEntity.pagePrefix + String(page),
                                       name:"Tất cả app · Trang \(page+1)", count:0))
        }
        return values
    }

    func entities(for identifiers:[String]) async throws -> [FolderEntity] {
        let folders = Self.choices()
        let modes = self.modes
        return identifiers.compactMap { id in
            if let item = modes.first(where:{$0.id == id}) { return item }
            guard let f = folders.first(where:{ $0.id == id || FolderEntity.folderPrefix + $0.id == id })
            else { return nil }
            return entity(f,keeping:id)
        }
    }

    func suggestedEntities() async throws -> [FolderEntity] {
        Self.choices().map { entity($0) } + modes
    }

    func defaultResult() async -> FolderEntity? {
        let folders = Self.choices()
        return (folders.first(where:{$0.id == Personal.folderID}) ?? folders.first).map { entity($0) }
    }
}
