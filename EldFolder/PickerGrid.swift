import SwiftUI

struct FolderEditorView: View {
    @Binding var folder: Folder
    let library: [AppItem]
    @State private var query = ""
    @State private var size = 0
    @State private var copied = false
    @State private var adding = false
    @State private var store = false
    @State private var help = false
    @State private var light = false
    @State private var more = false
    @State private var studio: AppItem?
    @State private var layout = false
    @State private var screen = false
    @State private var quick = false
    @State private var tooLong = false
    @Namespace private var motion
    @Environment(\.dismiss) private var close
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var cols: Int { folder.style.design.grid(size).columns }
    private var rows: Int { folder.style.design.grid(size).rows }
    private var capacity: Int { cols * rows }
    private var side: CGFloat { min(48, min(284 / CGFloat(cols), 232 / CGFloat(rows)) - 5) }
    private var animation: Animation? { reduced ? nil : .spring(duration:0.36,bounce:0.19) }
    private func key(_ item: AppItem) -> String { (item.bundleID ?? item.name) + "|" + item.urlScheme }
    private var catalog: [AppItem] {
        var seen = Set<String>()
        return (library + folder.apps).filter {
            !$0.isSpacer && seen.insert(key($0)).inserted && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))
        }
    }
    var body: some View {
        VStack(spacing:10) {
            HStack {
                Button { light.toggle() } label: { Image(systemName: light ? "moon.fill":"sun.max.fill") }
                Picker("Xem trước",selection:$size) {
                    Text("Nhỏ").tag(0)
                    Text("Trung bình").tag(1)
                    Text("Lớn").tag(2)
                }.pickerStyle(.segmented)
            }.padding(.horizontal)
            HStack {
                Button { layout = true } label: {
                    Label("Lưới \(rows)×\(cols) • Nền",systemImage:"slider.horizontal.3")
                }
                Spacer()
                Button { quick = true } label: { Label("AI App List",systemImage:"text.viewfinder") }
            }.padding(.horizontal).font(.subheadline.bold())
            preview
            HStack(spacing:18) {
                Button("Phủ màn hình",systemImage:"rectangle.split.1x2") { screen = true }
                NavigationLink { FolderOptions(folder:$folder) } label:{ Label("Xếp app",systemImage:"arrow.up.arrow.down") }
            }.font(.subheadline.bold())
            if folder.apps.count > capacity {
                Button("Xem tất cả \(folder.apps.count) mục") { more = true }.font(.caption)
            }
            HStack {
                Button {
                    guard let code = FolderCode.encode(folder) else { tooLong = true; return }
                    UIPasteboard.general.setItems([["public.utf8-plain-text":code]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(900)])
                    copied = true
                    Haptics.tap()
                } label: {
                    Label(copied ? "Đã sao chép":"Sao chép mã tiện ích",systemImage:copied ? "checkmark.circle.fill":"doc.on.doc")
                }.font(.subheadline.bold())
                Spacer()
                NavigationLink { LaunchSettings(folder:$folder) } label: {
                    Label("Cách mở",systemImage:"bolt.fill").font(.caption.bold())
                }
                Button {help = true} label:{ Image(systemName:"questionmark.circle") }
            }.padding(.horizontal)
            HStack {
                Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                TextField("Tìm ứng dụng",text:$query)
                if !query.isEmpty { Button { query = "" } label: { Image(systemName:"xmark.circle.fill") } }
                Button("App Store") { store = true }.font(.subheadline.bold()).fixedSize()
                Button { adding = true } label: { Image(systemName:"plus.circle.fill") }
            }.padding(10).background(.quaternary,in:RoundedRectangle(cornerRadius:13)).padding(.horizontal,12)
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:6),spacing:11) {
                    ForEach(catalog,id: \.launchKey) { item in tile(item) }
                }.padding(.horizontal,12).padding(.top,4)
            }.scrollDismissesKeyboard(.immediately)
        }
        .navigationTitle(folder.name).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement:.topBarTrailing) {
                NavigationLink { FolderOptions(folder:$folder) } label: { Image(systemName:"folder.badge.gearshape") }
                Button("Lưu") { close() }.fontWeight(.semibold)
            }
        }
        .alert("Mã quá dài",isPresented:$tooLong) { Button("OK") {} } message: { Text("Hãy giảm số ảnh riêng hoặc dùng bộ icon.") }
        .sheet(isPresented:$screen) { ScreenLayout(folder:$folder) }
        .sheet(isPresented:$layout) { LayoutStudio(folder:$folder,size:$size) }
        .sheet(isPresented:$quick) {
            QuickList(library:library,existing:folder.apps) { items in
                for item in items where !folder.apps.contains(where:{key($0) == key(item)}) { toggle(item) }
            }
        }
        .sheet(item:$studio) { source in
            AppStudio(draft:source) { value in
                if let i = folder.apps.firstIndex(where:{key($0) == key(source)}) {
                    folder.apps[i] = value
                } else if !folder.apps.contains(where:{key($0) == key(value)}) { toggle(value) }
            }
        }
        .sheet(isPresented:$help) { WidgetHelp() }
        .sheet(isPresented:$more) { ExpandedFolder(folder:folder) }
        .sheet(isPresented:$store) {
            AppStoreSearchView(seed:query) { items in
                for item in items {
                    if let i = folder.apps.firstIndex(where:{$0.sameApp(as:item)}) {
                        if item.custom != nil {
                            var updated = item
                            updated.id = folder.apps[i].id
                            folder.apps[i] = updated
                        }
                    } else { toggle(item) }
                }
                query = ""
                store = false
            }
        }
        .sheet(isPresented:$adding) {
            AddAppsView { items in
                for item in items where !folder.apps.contains(where: {key($0)==key(item)}) { toggle(item) }
                adding = false
            }
        }
        .onChange(of:folder) { copied = false }
    }

    private var preview: some View {
        VStack(spacing:5) {
            ForEach(0..<rows,id:\.self) { row in
                HStack(spacing:5) {
                    ForEach(0..<cols,id:\.self) { col in slot(row*cols+col) }
                }
            }
        }.padding(10)
        .background { Panel(style:folder.style).clipShape(RoundedRectangle(cornerRadius:22)) }
        .environment(\.colorScheme,light ? .light : .dark)
        .animation(animation,value:size)
        .animation(animation,value:folder.apps.map(\.id))
    }
    @ViewBuilder private func slot(_ i:Int) -> some View {
        ZStack {
            if !folder.apps.indices.contains(i) || folder.apps[i].isSpacer {
                RoundedRectangle(cornerRadius:side*0.23)
                    .strokeBorder(.secondary.opacity(0.42),style:StrokeStyle(lineWidth:1,dash:[4,3]))
            }
            if capacity > 1 && i == capacity-1 && folder.apps.count > capacity {
                Button {more = true} label: { Image(systemName:"ellipsis").frame(width:side,height:side) }
            } else if folder.apps.indices.contains(i) && !folder.apps[i].isSpacer {
                let item = folder.apps[i]
                Button { if item.needsTarget { studio = item } else { toggle(item) } } label: {
                    AppIconView(app:item,size:side*folder.style.iconScale,cornerStyle:folder.style.cornerStyle,style:folder.style)
                        .matchedGeometryEffect(id:key(item),in:motion,properties:.frame,isSource:true)
                }.buttonStyle(PressTile())
                .overlay(alignment:.bottomTrailing) {
                    if item.needsTarget { Image(systemName:"pencil.circle.fill").font(.caption).foregroundStyle(.white,.orange).allowsHitTesting(false) }
                }
                .contextMenu { Button("Sửa ứng dụng",systemImage:"pencil") { studio = item } }
                .transition(.scale(scale:0.65).combined(with:.opacity))
            }
        }.frame(width:side,height:side)
    }

    private func tile(_ item:AppItem) -> some View {
        let actual = folder.apps.first {key($0)==key(item)} ?? item
        let selected = folder.apps.contains {key($0)==key(item)}
        return Button { toggle(item) } label: {
            VStack(spacing:3) {
                ZStack(alignment:.topTrailing) {

                    if selected {
                        AppIconView(app:actual,size:47,style:folder.style)
                        Image(systemName:"checkmark.circle.fill").symbolRenderingMode(.palette)
                            .foregroundStyle(.white,.blue).font(.caption).background(.white,in:Circle()).offset(x:2,y:-2)
                    } else {
                        AppIconView(app:item,size:47).matchedGeometryEffect(id:key(item),in:motion,isSource:true)
                    }
                }
                Text(actual.name).font(.system(size:10)).lineLimit(1).minimumScaleFactor(0.8).frame(height:13)
            }.frame(maxWidth:.infinity,alignment:.center)
        }.buttonStyle(PressTile())
        .contextMenu { Button(selected ? "Sửa ứng dụng" : "Sửa rồi thêm",systemImage:"pencil") { studio = actual } }
    }
    private func toggle(_ item: AppItem) {
        var item = item
        if folder.apps.contains(where: { $0.id == item.id && key($0) != key(item) }) { item.id = UUID().uuidString }
        Haptics.tap()
        withAnimation(animation) {
            if let i = folder.apps.firstIndex(where:{key($0)==key(item)}) { folder.apps.remove(at:i) }
            else { folder.apps.append(item) }
        }
        if folder.apps.contains(where:{$0.id == item.id}) && !IconStore.hasBundled(item) {
            Task {
                if let name = await IconStore.fetchIcon(for:item), let i = folder.apps.firstIndex(where:{$0.id == item.id}) {
                    folder.apps[i].iconFileName = name
                }
            }
        }
    }
}
