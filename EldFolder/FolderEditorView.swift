import SwiftUI
import UIKit

struct FolderEditorView: View {
    @Binding var folder: Folder
    @State private var showingAddApps = false
    @State private var launchFailed = false
    @State private var iconTask: Task<Void, Never>?
    @State private var previewSize = 0 // 0 nhỏ, 1 vừa, 2 lớn, 3 khóa

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    FolderIconView(folder: folder, size: 52)
                    TextField("folder.name", text: $folder.name)
                        .font(.headline)
                        .onSubmit { normalizeName() }
                }
                NavigationLink {
                    FolderStyleEditorView(folder: $folder)
                } label: {
                    Label("folderDetail.iconStyle", systemImage: "paintpalette")
                }
            }

            Section {
                Picker("folderDetail.preview", selection: $previewSize) {
                    Text("preview.small").tag(0)
                    Text("preview.medium").tag(1)
                    Text("preview.large").tag(2)
                    Text("preview.lock").tag(3)
                }
                .pickerStyle(.segmented)
                previewGrid
                let capacity = [9, 18, 36, 8][previewSize]
                if folder.apps.count > capacity {
                    Text(String(format: String(localized: "folderDetail.hiddenApps"),
                                folder.apps.count - capacity))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section {
                if folder.apps.isEmpty {
                    Text("folderDetail.empty")
                        .foregroundStyle(.secondary)
                }
                ForEach(folder.apps) { app in
                    Button {
                        testLaunch(app)
                    } label: {
                        HStack(spacing: 12) {
                            AppIconView(app: app, size: 40,
                                        cornerStyle: folder.style.cornerStyle)
                            VStack(alignment: .leading) {
                                Text(app.name).foregroundStyle(.primary)
                                Text(app.urlScheme.isEmpty
                                     ? (app.appStoreURL ?? "")
                                     : app.urlScheme)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.forward.app")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { folder.apps.remove(atOffsets: $0) }
                .onMove { folder.apps.move(fromOffsets: $0, toOffset: $1) }
            } header: {
                Text(String(format: String(localized: "folder.appsCount"), folder.apps.count))
            } footer: {
                Text("folderDetail.hint")
            }

            Section {
                Button {
                    showingAddApps = true
                } label: {
                    Label("folderDetail.addApps", systemImage: "plus.circle")
                }
                Button {
                    var spacer = AppItem(name: String(localized: "folderDetail.spacer"),
                                         urlScheme: "")
                    spacer.isSpacer = true
                    folder.apps.append(spacer)
                    Haptics.tap()
                } label: {
                    Label("folderDetail.addSpacer", systemImage: "square.dashed")
                }
            }
        }
        .navigationTitle(folder.name)
        .toolbar { EditButton() }
        .sheet(isPresented: $showingAddApps) {
            AddAppsView { newApps in
                addApps(newApps)
            }
        }
        .alert("folderDetail.launchFailed", isPresented: $launchFailed) {
            Button("common.done", role: .cancel) {}
        }
        .task {
            await fetchMissingIcons()
        }
        .onDisappear {
            normalizeName()
            iconTask?.cancel()
        }
    }

    private var previewGrid: some View {
        let columns = [3, 6, 6, 4][previewSize]
        let capacity = [9, 18, 36, 8][previewSize]
        let shown = Array(folder.apps.prefix(capacity))
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns),
            spacing: 6
        ) {
            ForEach(shown) { app in
                if app.isSpacer {
                    Color.clear.frame(height: 40)
                } else {
                    Button { testLaunch(app) } label: {
                        VStack(spacing: 2) {
                            AppIconView(app: app, size: 40,
                                        cornerStyle: folder.style.cornerStyle)
                            if folder.style.showNames {
                                Text(app.name).font(.caption2).lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(8)
        .background(folder.style.backgroundStyle == .transparent
                    ? Color.secondary.opacity(0.12)
                    : folder.style.color1.opacity(0.35),
                    in: RoundedRectangle(cornerRadius: 16))
    }

    private func normalizeName() {
        let trimmed = folder.name.trimmingCharacters(in: .whitespaces)
        folder.name = trimmed.isEmpty ? String(localized: "folders.new") : trimmed
    }

    private func addApps(_ newApps: [AppItem]) {
        // Chống thêm trùng: đối chiếu bundleID hoặc scheme+tên
        let existing = Set(folder.apps.map {
            $0.bundleID ?? ($0.urlScheme + $0.name)
        })
        let fresh = newApps.filter {
            !existing.contains($0.bundleID ?? ($0.urlScheme + $0.name))
        }
        folder.apps.append(contentsOf: fresh)
        Haptics.tap()
        iconTask?.cancel()
        iconTask = Task { await fetchMissingIcons() }
    }

    /// Tải icon thật cho các app chưa có (hoặc file cache đã bị xóa),
    /// song song, rồi áp kết quả một lần để tránh reload widget liên tục.
    private func fetchMissingIcons() async {
        let missing = folder.apps.filter {
            !IconStore.fileExists(fileName: $0.iconFileName)
        }
        guard !missing.isEmpty else { return }
        var results: [String: String] = [:]
        await withTaskGroup(of: (String, String?).self) { group in
            for app in missing {
                group.addTask { (app.id, await IconStore.fetchIcon(for: app)) }
            }
            for await (id, fileName) in group {
                if let fileName { results[id] = fileName }
            }
        }
        guard !Task.isCancelled, !results.isEmpty else { return }
        for index in folder.apps.indices {
            if let fileName = results[folder.apps[index].id] {
                folder.apps[index].iconFileName = fileName
            }
        }
    }

    /// Mở thử: thử scheme trước (canOpenURL chỉ đúng với 50 scheme
    /// đã khai báo), thất bại mới chuyển sang trang App Store.
    private func testLaunch(_ app: AppItem) {
        Haptics.tap()
        let storeURL = app.appStoreURL.flatMap(URL.init(string:))
        if app.hasValidScheme,
           let url = URL(string: AppItem.normalizedScheme(app.urlScheme)) {
            UIApplication.shared.open(url) { success in
                if !success {
                    if let storeURL {
                        UIApplication.shared.open(storeURL)
                    } else {
                        launchFailed = true
                    }
                }
            }
        } else if let storeURL {
            UIApplication.shared.open(storeURL)
        } else {
            launchFailed = true
        }
    }
}
