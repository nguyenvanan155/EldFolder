import SwiftUI
import UIKit

enum Haptics {
    static func tap() {
        guard FolderStore.loadSettings().hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

struct ContentView: View {
    @State private var folders: [Folder] = FolderStore.load(migrate: true)
    @State private var showingSettings = false
    @State private var renamingFolder: Folder?
    @State private var renameText = ""
    @State private var pendingDelete: Folder?
    @State private var saveTask: Task<Void, Never>?
    @Environment(\.scenePhase) private var scenePhase

    @Namespace private var zoom
    @State private var expanded: Folder?
    @State private var path = [String]()
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        TabView {
            Tab("Thư mục", systemImage: "square.grid.2x2.fill") { dashboard }
            Tab("Tiện ích", systemImage: "rectangle.3.group") {
                NavigationStack {
                    List {
                        Section("FolderX • Thư mục") {
                            Text("1. Tạo thư mục, thêm app, sắp xếp và chọn nền. Nhấn Sao chép mã tiện ích.")
                            Text("2. Trên màn hình chính, thêm FolderX • Thư mục. Nhấn giữ → Sửa tiện ích → dán mã. Sau khi sửa thư mục, hãy dán mã mới.")
                            Text("3. Để tự động cho 9, 18 hoặc 36 vị trí. Nhập số hàng và cột từ 1 đến 7 để đổi mật độ. Nhấn … để xem thêm.")
                            Text("Liên kết có thể mở web nếu ứng dụng không hỗ trợ. Khi đó hãy dùng FolderX Direct.")
                        }
                        Section("FolderX Direct") {
                            Text("Trong Sửa tiện ích, chọn từng ô → Get Started → Open App… → chọn app. Đừng chọn tác vụ Open trong mục của Facebook hay Instagram.")
                            Text("Nếu tên tác vụ chỉ là Open, dán mã thư mục theo đúng thứ tự ô vào Mã icon. Mã chỉ định hình ảnh, không thay đổi tác vụ của iOS.")
                        }
                    }.navigationTitle("Tiện ích")
                }
            }
            Tab("Cài đặt", systemImage: "gearshape.fill") { SettingsView(folders: $folders) }
        }
        .onOpenURL { url in
            guard url.scheme == "eldfolder", url.host == "folder" else { return }
            expanded = folders.first { $0.id == url.lastPathComponent }
        }
        .sheet(item: $expanded) { folder in ExpandedFolder(folder: folder) }
    }

    private var dashboard: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    Button {
                        createFolder()
                    } label: {
                        Label("Tạo thư mục", systemImage: "plus.circle.fill").font(.headline)
                    }
                }
                Section {
                    ForEach($folders) { $folder in
                        NavigationLink(value: folder.id) {
                            HStack(spacing: 12) {
                                MiniGrid(folder: folder, side: 94)
                                    .matchedTransitionSource(id: folder.id, in: zoom)
                                VStack(alignment: .leading) {
                                    Text(folder.name).font(.headline)
                                Text(folder.style.backgroundStyle == .transparent ? "Trong suốt" : (folder.style.backgroundStyle == .solid ? "Đơn sắc" : "Chuyển màu")).font(.caption).foregroundStyle(.secondary)
                                    Text(String(format: String(localized: "folder.appsCount"),
                                                folder.apps.count))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .contextMenu {
                            Button {
                                renameText = folder.name
                                renamingFolder = folder
                            } label: {
                                Label("folder.rename", systemImage: "pencil")
                            }
                            Button {
                                duplicate(folder)
                            } label: {
                                Label("folder.duplicate", systemImage: "plus.square.on.square")
                            }
                            Button(role: .destructive) {
                                requestDelete(folder)
                            } label: {
                                Label("folder.delete", systemImage: "trash")
                            }
                        }
                    }
                    .onDelete { offsets in
                        // Thư mục có app thì hỏi xác nhận trước
                        if let index = offsets.first, !folders[index].apps.isEmpty {
                            pendingDelete = folders[index]
                        } else {
                            folders.remove(atOffsets: offsets)
                        }
                    }
                    .onMove { folders.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    if folders.isEmpty {
                        Text("folders.empty")
                    } else {
                        Text("folders.hint")
                    }
                }
            }
            .navigationDestination(for: String.self) { id in
                if let i = folders.firstIndex(where: { $0.id == id }) {
                    if reduced {
                        FolderEditorView(folder: $folders[i])
                    } else {
                        FolderEditorView(folder: $folders[i])
                            .navigationTransition(.zoom(sourceID: id, in: zoom))
                    }
                }
            }
            .navigationTitle("Thư mục")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("settings.title")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack {
                        EditButton()
                        Button {
                            createFolder()
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("folders.new")
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView(folders: $folders)
            }
            .alert("folder.rename", isPresented: Binding(
                get: { renamingFolder != nil },
                set: { if !$0 { renamingFolder = nil } }
            )) {
                TextField("folder.name", text: $renameText)
                Button("common.cancel", role: .cancel) { renamingFolder = nil }
                Button("common.save") {
                    let trimmed = renameText.trimmingCharacters(in: .whitespaces)
                    if let target = renamingFolder,
                       let index = folders.firstIndex(where: { $0.id == target.id }),
                       !trimmed.isEmpty {
                        folders[index].name = trimmed
                    }
                    renamingFolder = nil
                }
            }
            .confirmationDialog(
                "folder.deleteConfirm",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("folder.delete", role: .destructive) {
                    if let target = pendingDelete {
                        folders.removeAll { $0.id == target.id }
                    }
                    pendingDelete = nil
                }
                Button("common.cancel", role: .cancel) { pendingDelete = nil }
            }
            .onChange(of: folders) { _, newValue in
                // Debounce: gõ tên/kéo ColorPicker không lưu + reload
                // widget theo từng ký tự (đốt ngân sách reload của iOS)
                saveTask?.cancel()
                saveTask = Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled else { return }
                    FolderStore.save(newValue)
                }
            }
            .task { await prefetchMissingIcons() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    saveTask?.cancel()
                    FolderStore.save(folders)
                }
            }
        }
    }

    /// Tải icon thật cho app chưa có icon (kể cả thư mục mẫu) để
    /// widget hiện icon thật thay vì ô màu.
    private func createFolder() {
        let new = Folder(name: "Thư mục " + String(folders.count + 1), sortOrder: folders.count)
        folders.append(new)
        Haptics.tap()
        path.append(new.id)
    }

    private func prefetchMissingIcons() async {
        for folder in folders {
            for app in folder.apps where !app.isSpacer && !IconStore.hasBundled(app) && app.iconFileName == nil {
                guard !Task.isCancelled else { return }
                if let file = await IconStore.fetchIcon(for: app),
                   let fi = folders.firstIndex(where: { $0.id == folder.id }),
                   let ai = folders[fi].apps.firstIndex(where: { $0.id == app.id }) {
                    folders[fi].apps[ai].iconFileName = file
                }
            }
        }
    }

    private func requestDelete(_ folder: Folder) {
        if folder.apps.isEmpty {
            folders.removeAll { $0.id == folder.id }
        } else {
            pendingDelete = folder
        }
    }

    private func duplicate(_ folder: Folder) {
        var copy = folder
        copy.id = UUID().uuidString
        copy.name = folder.name + String(localized: "folder.copySuffix")
        // Sao chép file icon sang tên mới, không dùng chung với bản gốc
        copy.apps = folder.apps.map { app in
            var item = app
            item.id = UUID().uuidString
            item.iconFileName = IconStore.copyIcon(
                from: app.iconFileName, to: "app-\(item.id).png")
            return item
        }
        copy.style.customImageFileName = IconStore.copyIcon(
            from: folder.style.customImageFileName, to: "folder-\(copy.id).png")
        if let index = folders.firstIndex(where: { $0.id == folder.id }) {
            folders.insert(copy, at: index + 1)
        } else {
            folders.append(copy)
        }
        Haptics.tap()
    }
}
