import SwiftUI
import UIKit

enum Haptics {
    static func tap() {
        guard FolderStore.loadSettings().hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

struct ContentView: View {
    @State private var folders: [Folder] = FolderStore.load()
    @State private var showingSettings = false
    @State private var renamingFolder: Folder?
    @State private var renameText = ""

    var body: some View {
        NavigationStack {
            List {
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
                                folders.removeAll { $0.id == folder.id }
                            } label: {
                                Label("folder.delete", systemImage: "trash")
                            }
                        }
                    }
                    .onDelete { folders.remove(atOffsets: $0) }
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
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .alert("folder.rename", isPresented: Binding(
                get: { renamingFolder != nil },
                set: { if !$0 { renamingFolder = nil } }
            )) {
                TextField("folder.name", text: $renameText)
                Button("common.cancel", role: .cancel) { renamingFolder = nil }
                Button("common.save") {
                    if let target = renamingFolder,
                       let index = folders.firstIndex(where: { $0.id == target.id }),
                       !renameText.trimmingCharacters(in: .whitespaces).isEmpty {
                        folders[index].name = renameText
                    }
                    renamingFolder = nil
                }
            }
            .onChange(of: folders) { _, newValue in
                FolderStore.save(newValue)
            }
        }
    }

    private func duplicate(_ folder: Folder) {
        var copy = folder
        copy.id = UUID().uuidString
        copy.name = folder.name + String(localized: "folder.copySuffix")
        copy.apps = folder.apps.map { app in
            var item = app
            item.id = UUID().uuidString
            return item
        }
        if let index = folders.firstIndex(where: { $0.id == folder.id }) {
            folders.insert(copy, at: index + 1)
        } else {
            folders.append(copy)
        }
        Haptics.tap()
    }
}
