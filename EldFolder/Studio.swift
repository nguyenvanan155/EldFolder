import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

extension UIImage {
    func widgetJPEG(wallpaper: Bool = false) -> Data? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let ratio = size.width / max(1,size.height)
        let w: CGFloat = wallpaper ? min(300,650*ratio) : 180
        let target = CGSize(width:w,height:wallpaper ? w/ratio : w)
        guard min(target.width,target.height) >= 2 else { return nil }
        let scale = max(target.width/size.width,target.height/size.height)
        let rect = CGRect(x:(target.width-size.width*scale)/2,y:(target.height-size.height*scale)/2,
                          width:size.width*scale,height:size.height*scale)
        let resized = UIGraphicsImageRenderer(size:target,format:format).image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin:.zero,size:target))
            draw(in:rect)
        }
        if wallpaper {
            for quality:CGFloat in [0.68,0.45,0.28,0.12] {
                if let jpeg = resized.jpegData(compressionQuality:quality), jpeg.count < 24000 { return jpeg }
            }
        }
        return resized.jpegData(compressionQuality:wallpaper ? 0.10 : 0.86)
    }
}

struct PackShelf: View {
    let app: AppItem
    let select: (IconPack?) -> Void
    @Environment(\.dismiss) private var close
    @AppStorage("local.packs") private var data = Data()
    @State private var loading = ""
    @State private var error = ""
    @State private var importing = false
    private var packs: [IconPack] { (try? JSONDecoder().decode([IconPack].self,from:data)) ?? [] }

    var body: some View {
        List {
            Button("Dùng icon gốc",systemImage:"arrow.uturn.backward") { select(nil); close() }
            Section("Đã tải") {
                ForEach(packs,id:\.name) { pack in
                    Button {
                        select(pack)
                        close()
                    } label: {
                        HStack {
                            Text(pack.name).foregroundStyle(.primary)
                            Spacer()
                            sample(pack)
                        }
                    }
                }.onDelete { indices in
                    var all = packs
                    all.remove(atOffsets:indices)
                    data = (try? JSONEncoder().encode(all)) ?? data
                }
                Button("Nhập bộ icon JSON",systemImage:"folder") { importing = true }
            }
            Section("Bộ icon FolderX • SF Symbols") {
                ForEach(["Orbit","Sorbet","Ink"],id:\.self) { name in
                    Button {
                        Task { await download(name) }
                    } label: {
                        HStack {
                            VStack(alignment:.leading) {
                                Text(name).font(.headline)
                                Text(name == "Ink" ? "Đơn sắc" : name == "Orbit" ? "Neon viền mảnh" : "Pastel")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if loading == name { ProgressView() }
                            else { Image(systemName:packs.contains(where:{$0.name == name}) ? "arrow.clockwise" : "arrow.down.circle") }
                        }
                    }.disabled(!loading.isEmpty)
                }
                if !error.isEmpty { Text(error).foregroundStyle(.red).font(.caption) }
            }
        }.navigationTitle("Bộ icon")
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json]) { result in
            do {
                let file = try result.get()
                let access = file.startAccessingSecurityScopedResource()
                defer { if access { file.stopAccessingSecurityScopedResource() } }
                let handle = try FileHandle(forReadingFrom:file)
                defer { try? handle.close() }
                try install(handle.read(upToCount:65537) ?? Data())
            } catch { self.error = "Không đọc được bộ icon FolderX." }
        }
    }
    private func sample(_ pack:IconPack) -> some View {
        var style = FolderStyle()
        style.design.pack = pack
        var copy = app
        copy.custom = CustomIcons(storeID:app.artID)
        return HStack {
            AppIconView(app:copy,size:38,style:style)
            ForEach(AppCatalog.all.prefix(2)) { entry in AppIconView(app:entry.makeAppItem(),size:38,style:style) }
        }
    }
    private func install(_ bytes:Data) throws {
        guard bytes.count <= 65536 else { throw URLError(.dataLengthExceedsMaximum) }
        let pack = try JSONDecoder().decode(IconPack.self,from:bytes)
        guard pack.valid else { throw URLError(.cannotParseResponse) }
        data = try JSONEncoder().encode([pack] + packs.filter { $0.name != pack.name })
        error = ""
    }
    @MainActor private func download(_ name:String) async {
        loading = name
        defer { loading = "" }
        let url = URL(string:"https://raw.githubusercontent.com/nguyenvanan155/EldFolder/refs/heads/test/direct-ios27/Packs/\(name).json")!
        do {
            let (bytes,response) = try await URLSession.shared.data(from:url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            try install(bytes)
        } catch { self.error = "Tải thất bại. Thử lại hoặc nhập từ Tệp." }
    }
}

struct AppStudio: View {
    @State var draft: AppItem
    let save: (AppItem) -> Void
    @Environment(\.dismiss) private var close
    @State private var dark = false
    @State private var photo: PhotosPickerItem?
    @State private var bundleStatus = ""
    @State private var schemeStatus = ""
    @State private var photoError = false
    @State private var reading = false
    @State private var lookup = false
    private var bid: String { (draft.bundleID ?? "").trimmingCharacters(in:.whitespacesAndNewlines) }
    private var url: URL? { LaunchRoute.resolve(AppItem.normalizedScheme(draft.urlScheme),.scheme)?.url }
    private var valid: Bool {
        if draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return false }
        if !bid.isEmpty && !validBundle(bid) { return false }
        if !draft.urlScheme.isEmpty && url == nil { return false }
        switch draft.openingMethod {
        case .auto: return validBundle(bid) || url != nil
        case .widgetBundle,.backgroundBundle: return validBundle(bid)
        default: return url != nil
        }
    }
    private func setIcon(_ value:IconVariant?,night:Bool) {
        var config = draft.custom ?? CustomIcons()
        if night { config.dark = value } else { config.light = value }
        draft.custom = config
    }
    private var icons: some View {
        Section {
            HStack(spacing:16) {
                ForEach([false,true],id:\.self) { night in
                    Button {
                        dark = night
                    } label: {
                        VStack {
                            AppIconView(app:draft,size:80)
                                .environment(\.colorScheme,night ? .dark : .light)
                                .padding(7)
                                .overlay(RoundedRectangle(cornerRadius:25).stroke(dark == night ? Color.accentColor : .clear,lineWidth:3))
                            Text(night ? "Tối" : "Sáng").font(.subheadline.bold())
                        }.frame(maxWidth:.infinity)
                    }.buttonStyle(.plain)
                }
            }.padding(.vertical,6)
            LabeledContent("Nguồn icon gốc",value:IconStore.original(draft).source).font(.subheadline)
            PhotosPicker(selection:$photo,matching:.images) {
                Label(dark ? "Chọn ảnh tối" : "Chọn ảnh sáng",systemImage:"photo")
            }
            NavigationLink {
                PackShelf(app:draft) { pack in
                    setIcon(pack.map { IconVariant(tile:$0.tile(draft)) } ?? IconVariant(original:true),night:dark)
                }
            } label: { Label("Bộ icon",systemImage:"square.grid.2x2") }
            Button("Đặt lại theo thư mục") { setIcon(nil,night:dark) }
            if photoError { Text("Không đọc được ảnh.").foregroundStyle(.red) }
        } footer: { Text("Khi chưa chọn icon tối, FolderX dùng icon sáng. Icon riêng ưu tiên hơn bộ icon của thư mục.") }
    }
    var body: some View {
        NavigationStack {
            Form {
                icons
                Section("Thông tin ứng dụng") {
                    TextField("Tên ứng dụng",text:$draft.name)
                    Button("Ghép với App Store",systemImage:"magnifyingglass") { lookup = true }
                    Text("Bundle ID").font(.subheadline.bold())
                    TextField("com.example.app",text:Binding(get:{draft.bundleID ?? ""},set:{draft.bundleID = $0}))
                        .onChange(of:draft.bundleID) { bundleStatus = "" }
                    if let match = IconStore.matchedStoreID(draft), match != bid, validBundle(match) {
                        Button("Dùng ID trên App Store · \(match)") { draft.bundleID = match }.font(.caption)
                    }
                    if let original = draft.custom?.storeID, original != bid {
                        Button("Khôi phục \(original)") { draft.bundleID = original }.font(.caption)
                    }
                    Button("Thử Bundle ID",systemImage:"play.fill") { bundleStatus = LaunchCheck.request(bid,from:"App") }
                        .disabled(!validBundle(bid))
                    if !bundleStatus.isEmpty { Text(bundleStatus).font(.caption) }
                    Text("URL Scheme").font(.subheadline.bold())
                    TextField("example://",text:$draft.urlScheme).onChange(of:draft.urlScheme) { schemeStatus = "" }
                    Button("Thử URL Scheme",systemImage:"play.fill") {
                        if let url { UIApplication.shared.open(url) { ok in
                            if url == self.url { schemeStatus = ok ? "iOS đã nhận URL" : "Không mở được URL" }
                        } }
                    }.disabled(url == nil)
                    if !schemeStatus.isEmpty { Text(schemeStatus).font(.caption) }
                }.textInputAutocapitalization(.never).autocorrectionDisabled().buttonStyle(.borderless)
                Section {
                    Picker("Cách mở",selection:$draft.openingMethod) {
                        ForEach(OpeningMethod.allCases,id:\.self) { Text($0.title).tag($0) }
                    }
                } footer: {
                    Text("Tự động ưu tiên Bundle ID. Với bản IPA ký lại, nhập ID mới và giữ nguyên ảnh từ App Store. Dùng C để chọn URL Scheme.")
                }
            }.scrollDismissesKeyboard(.interactively)
            .navigationTitle("Sửa ứng dụng").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Hủy") { close() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Lưu") {
                        draft.bundleID = bid.isEmpty ? nil : bid
                        draft.urlScheme = AppItem.normalizedScheme(draft.urlScheme)
                        draft.name = draft.name.trimmingCharacters(in:.whitespacesAndNewlines)
                        save(draft)
                        close()
                    }.disabled(!valid || reading)
                }
            }
            .sheet(isPresented:$lookup) {
                AppStoreSearchView(seed:draft.name) { matches in
                    guard let match = matches.first else { return }
                    draft.bundleID = match.bundleID
                    draft.trackID = match.trackID
                    draft.artworkURL = match.artworkURL
                    draft.urlScheme = match.urlScheme
                    draft.openingMethod = .auto
                    var custom = draft.custom ?? CustomIcons()
                    custom.storeID = match.bundleID
                    draft.custom = custom
                    lookup = false
                }
            }
            .onAppear {
                if draft.custom?.storeID == nil, let id = draft.bundleID, !id.isEmpty {
                    var config = draft.custom ?? CustomIcons()
                    config.storeID = id
                    draft.custom = config
                }
            }
            .task {
                if !IconStore.hasBundled(draft), draft.iconFileName == nil, let file = await IconStore.fetchIcon(for:draft) { draft.iconFileName = file }
            }
            .onChange(of:photo) { _, item in
                guard let item else { return }
                let night = dark
                reading = true
                Task {
                    defer { photo = nil; reading = false }
                    guard let data = try? await item.loadTransferable(type:Data.self),
                          let jpeg = UIImage(data:data)?.widgetJPEG() else { photoError = true; return }
                    setIcon(IconVariant(photo:jpeg),night:night)
                    photoError = false
                }
            }
        }
    }
}
