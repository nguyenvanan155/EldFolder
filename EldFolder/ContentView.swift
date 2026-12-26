import SwiftUI
import WidgetKit

enum Haptics {
    static func tap() {
        if FolderStore.loadSettings().hapticsEnabled { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    }
}

struct ContentView: View {
    @State private var folders = FolderStore.load(migrate: true)
    @State private var path = [String]()
    @State private var editing: Folder?
    @State private var expanded: Folder?
    @State private var pending: Folder?
    @State private var selecting = false
    @State private var help = false
    @State private var tab = 0
    @State private var search = ""
    @State private var store = false
    @State private var adding = false
    @State private var studio: AppItem?
    @State private var picked: AppItem?
    @State private var repair: AppItem?
    @AppStorage("personal.initialized.v1") private var installed = false
    @State private var library: [AppItem] = {
        if let d = UserDefaults.standard.data(forKey:"library"), let a = try? JSONDecoder().decode([AppItem].self,from:d) { return a }
        return AppCatalog.all.prefix(90).map { $0.makeAppItem() }
    }()
    @Namespace private var zoom
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        TabView(selection: $tab) {
            Tab("Thư mục", systemImage: "folder.fill", value: 0) { home }
            Tab("Ứng dụng", systemImage: "square.grid.2x2.fill", value: 1) { apps }
            Tab("Cài đặt", systemImage: "gearshape.fill", value: 2) { SettingsView(folders: $folders) }
        }
        .onAppear {
            if !installed && !Personal.items.isEmpty {
                let keys = Set(Personal.items.map(\.launchKey))
                let other = library.filter { !keys.contains($0.launchKey) || $0.custom != nil || $0.openingMethod != .auto }
                let oldIDs = Set(other.map(\.id))
                library = Personal.items.filter { !oldIDs.contains($0.id) } + other
                if !folders.contains(where:{$0.id == Personal.folderID}) {
                    folders.insert(Personal.initial ?? Personal.folder,at:0)
                }
                FolderStore.save(folders)
                UserDefaults.standard.set(try? JSONEncoder().encode(library),forKey:"library")
                installed = true
            }
        }
        .onChange(of: folders) { FolderStore.save(folders) }
        .onChange(of: library) {
            UserDefaults.standard.set(try? JSONEncoder().encode(library), forKey:"library")
        }
        .onOpenURL { url in
            guard url.scheme == "eldfolder" else { return }
            if url.host == "target" {
                let key = url.lastPathComponent
                repair = folders.flatMap(\.apps).first(where:{$0.custom?.resource == key}) ?? library.first(where:{$0.custom?.resource == key})
                return
            }
            guard url.host == "folder" else { return }
            expanded = folders.first { $0.id == url.lastPathComponent }
        }
        .sheet(item:$repair) { original in
            AppStudio(draft:original) { changed in
                guard let resource = original.custom?.resource else { return }
                for i in library.indices where library[i].custom?.resource == resource {
                    library[i] = changed
                }
                for i in folders.indices {
                    for j in folders[i].apps.indices where folders[i].apps[j].custom?.resource == resource && folders[i].apps[j].needsTarget {
                        var updated = changed
                        updated.id = folders[i].apps[j].id
                        folders[i].apps[j] = updated
                    }
                }
            }
        }
        .sheet(item:$expanded) { ExpandedFolder(folder:$0) }
        .sheet(item:$editing) { draft in
            Composer(draft: draft) { result in
                if let i = folders.firstIndex(where: {$0.id == result.id}) { folders[i] = result }
                else { withAnimation { folders.append(result) } }
            }
        }
        .sheet(isPresented:$help) { WidgetHelp() }
        .alert("Xoá thư mục?",isPresented: Binding(get:{pending != nil},set:{if !$0 {pending = nil}}),presenting: pending) { value in
            Button("Xoá",role:.destructive) { withAnimation { folders.removeAll { $0.id == value.id } } }
            Button("Huỷ",role:.cancel) {}
        }
    }

    private var home: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())], spacing:22) {
                    ForEach(folders) { folder in
                        Button {
                            if selecting { editing = folder } else { path.append(folder.id) }
                        } label: {
                            VStack(spacing:5) {
                                GeometryReader { geo in
                                    MiniGrid(folder:folder,side:geo.size.width)
                                        .matchedTransitionSource(id:folder.id,in:zoom)
                                }.aspectRatio(1,contentMode:.fit)
                                Text(folder.name).font(.headline).lineLimit(1)
                                Text("\(folder.apps.filter{!$0.isSpacer}.count) ứng dụng").font(.caption).foregroundStyle(.secondary)
                            }
                        }.buttonStyle(PressTile())
                        .overlay(alignment:.topLeading) {
                            if selecting {
                                Button { pending = folder } label: {
                                    Image(systemName:"minus.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white,.red).font(.title2)
                                }
                            }
                        }
                        .contextMenu {
                            Button("Tên và màu",systemImage:"paintpalette") { editing = folder }
                            Button("Mở rộng",systemImage:"arrow.up.left.and.arrow.down.right") { expanded = folder }
                            Button("Nhân bản",systemImage:"plus.square.on.square") {
                                var copy = folder
                                copy.id = UUID().uuidString
                                copy.name += " 2"
                                folders.append(copy)
                            }
                            Button("Xoá",systemImage:"trash",role:.destructive) { pending = folder }
                        }
                    }
                }.padding(.horizontal,20).padding(.top,10)
                if folders.isEmpty {
                    Button("Tạo thư mục đầu tiên") { newFolder() }.buttonStyle(.borderedProminent)
                }
            }
            .navigationTitle("Thư mục")
            .toolbar {
                ToolbarItem(placement:.topBarLeading) {
                    Menu {
                        Button("Tên A–Z") { withAnimation { folders.sort {$0.name < $1.name} } }
                        Button("Nhiều ứng dụng nhất") { withAnimation { folders.sort {$0.apps.count > $1.apps.count} } }
                        if !Personal.items.isEmpty && !folders.contains(where:{$0.id == Personal.folderID}) {
                            Button("Thêm lại thư mục iPhone") { folders.insert(Personal.folder,at:0) }
                        }
                        Button("Cách thêm widget") { help = true }
                    } label: { Image(systemName:"arrow.up.arrow.down") }
                }
                ToolbarItemGroup(placement:.topBarTrailing) {
                    Button(selecting ? "Xong" : "Chọn") { withAnimation { selecting.toggle() } }
                    Button { newFolder() } label: { Image(systemName:"plus") }
                }
            }
            .navigationDestination(for:String.self) { id in
                if let i = folders.firstIndex(where: {$0.id == id}) {
                    if reduced { FolderEditorView(folder:$folders[i],library:library) }
                    else {
                        FolderEditorView(folder:$folders[i],library:library)
                            .navigationTransition(.zoom(sourceID:id,in:zoom))
                    }
                }
            }
        }
    }

    private func newFolder() {
        var f = Folder(name:"",sortOrder:folders.count)
        f.style.backgroundStyle = .gradient
        f.style.colorHex1 = "#5BD9FF"
        f.style.colorHex2 = "#1255FF"
        editing = f
    }

    private func insert(_ items:[AppItem]) {
        for app in items {
            if let i = library.firstIndex(where: { $0.sameApp(as:app) }) {
                library.remove(at:i)
            }
            library.insert(app,at:0)
            Task {
                if !IconStore.hasBundled(app), let icon = await IconStore.fetchIcon(for:app),
                   let i = library.firstIndex(where: {$0.id == app.id}) { library[i].iconFileName = icon }
            }
        }
    }
    private var apps: some View {
        NavigationStack {
            List {
                Button { store = true } label: {
                    Label("Tìm trên App Store",systemImage:"magnifyingglass.circle.fill").font(.headline)
                }
                ForEach(library.filter {search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)}) { item in
                    Button { picked = item } label: {
                        HStack {
                            AppIconView(app:item,size:44)
                            VStack(alignment:.leading) {
                                Text(item.name).foregroundStyle(.primary)
                                Text(item.bundleID ?? item.urlScheme).font(.caption).lineLimit(1).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName:"plus.circle")
                        }
                    }
                    .swipeActions(edge:.leading) { Button("Sửa",systemImage:"pencil") { studio = item }.tint(.blue) }
                    .swipeActions {
                        Button("Bỏ",role:.destructive) { library.removeAll {$0.id == item.id} }
                    }
                }
            }.navigationTitle("Ứng dụng")
            .searchable(text:$search,prompt:"Tìm trong danh mục")
            .toolbar { Button { adding = true } label:{Image(systemName:"plus")} }
            .sheet(isPresented:$store) {
                AppStoreSearchView(seed:search) { items in
                    insert(items)
                    store = false
                    search = ""
                }
            }
            .sheet(isPresented:$adding) {
                AddAppsView { items in
                    insert(items)
                    adding = false
                }
            }
            .sheet(item:$studio) { old in
                AppStudio(draft:old) { changed in
                    if let i = library.firstIndex(where:{$0.id == old.id}) { library[i] = changed }
                    for i in folders.indices {
                        for j in folders[i].apps.indices where folders[i].apps[j].sameApp(as:old) {
                            var replacement = changed
                            replacement.id = folders[i].apps[j].id
                            if changed.openingMethod == old.openingMethod { replacement.openingMethod = folders[i].apps[j].openingMethod }
                            if changed.custom?.light == old.custom?.light { replacement.custom?.light = folders[i].apps[j].custom?.light }
                            if changed.custom?.dark == old.custom?.dark { replacement.custom?.dark = folders[i].apps[j].custom?.dark }
                            folders[i].apps[j] = replacement
                        }
                    }
                }
            }
            .confirmationDialog("Thêm vào thư mục",isPresented:Binding(get:{picked != nil},set:{if !$0 {picked = nil}}),titleVisibility:.visible,presenting:picked) { item in
                Button("Sửa ứng dụng trong thư viện và thư mục") { studio = item }
                ForEach(folders) { f in
                    Button(f.name) {
                        if let i = folders.firstIndex(where: {$0.id == f.id}), !folders[i].apps.contains(where: {$0.sameApp(as:item)}) {
                            var value = item
                            value.id = UUID().uuidString
                            folders[i].apps.append(value)
                            Haptics.tap()
                        }
                    }
                }
                Button("Tạo thư mục") { editing = Folder(name:"",apps:[item]) }
            }
        }
    }
}

struct PressTile: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed && !reduced ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.66 : 1)
            .animation(.spring(duration:0.23,bounce:0.18),value:configuration.isPressed)
    }
}

struct WidgetHelp: View {
    @Environment(\.dismiss) private var close
    var body: some View {
        NavigationStack {
            List {
                Section("FolderX • Thư mục") {
                    Text("Nhấn giữ widget → Sửa tiện ích → Thư mục. Chọn tên thư mục bạn đã lưu. Mục Tất cả app dùng thứ tự gốc. Để dùng mã, chọn Dùng mã đã dán rồi dán mã FX2 vào ô bên dưới.")
                    Text("Nhấn giữ icon trong thư mục để sửa. Mã có thể chứa ảnh và liên kết cá nhân. Chỉ lưu trong bộ nhớ tạm trên máy 15 phút. Tối đa 49 vị trí, ô … mở phần còn lại.")
                    Text("Với ứng dụng có Bundle ID, chế độ tự động sẽ thử mở từ widget trước. Không tự chuyển sang Safari khi bị từ chối.")
                }
                Section("FolderX • Bundle ID") {
                    Text("Hàng D yêu cầu mở bằng Bundle ID từ widget. Hàng E dùng tiến trình chạy nền. Chọn Cách mở trong thư mục nếu muốn đổi riêng cho từng ứng dụng.")
                }
                Section("FolderX Direct") {
                    Text("Sửa tiện ích → chọn ô → Get Started → Open App… → chọn app. Tránh Open trong nhóm Facebook, Instagram vì có thể hiện thêm lựa chọn.")
                    Text("Nếu thiếu hình, dán mã thư mục cùng thứ tự vào Mã icon. Mã không thay đổi hành động. Nhỏ 9, vừa 18, lớn 36 ô.")
                }
            }.navigationTitle("Thêm widget").toolbar { Button("Xong") { close() } }
        }
    }
}
