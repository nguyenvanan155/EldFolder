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

    var body: some View {
        NavigationStack {
            List {
                if !FolderStore.isAppGroupAvailable {
                    Section {
                        Label("appGroup.warning", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .font(.callout)
                    }
                }
                Section {
                    ForEach($folders) { $folder in
                        NavigationLink {
                            FolderEditorView(folder: $folder)
                        } label: {
                            HStack(spacing: 12) {
                                FolderIconView(folder: folder, size: 44)
                                VStack(alignment: .leading) {
                                    Text(folder.name).font(.headline)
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
            .navigationTitle("folders.title")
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
                            folders.append(Folder(
                                name: String(localized: "folders.new"),
                                sortOrder: folders.count))
                            Haptics.tap()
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
    private func prefetchMissingIcons() async {
        var changed = false
        for fi in folders.indices {
            for ai in folders[fi].apps.indices
            where folders[fi].apps[ai].iconFileName == nil
                && !folders[fi].apps[ai].isSpacer {
                if let fileName = await IconStore.fetchIcon(for: folders[fi].apps[ai]) {
                    folders[fi].apps[ai].iconFileName = fileName
                    changed = true
                }
            }
        }
        if changed { FolderStore.save(folders) }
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
