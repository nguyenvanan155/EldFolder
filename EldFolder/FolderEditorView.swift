import SwiftUI
import UIKit

struct FolderEditorView: View {
    @Binding var folder: Folder
    @State private var showingAddApps = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    FolderIconView(folder: folder, size: 52)
                    TextField("folder.name", text: $folder.name)
                        .font(.headline)
                }
                NavigationLink {
                    FolderStyleEditorView(folder: $folder)
                } label: {
                    Label("folderDetail.iconStyle", systemImage: "paintpalette")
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
            }
        }
        .navigationTitle(folder.name)
        .toolbar { EditButton() }
        .sheet(isPresented: $showingAddApps) {
            AddAppsView { newApps in
                addApps(newApps)
            }
        }
        .task {
            await fetchMissingIcons()
        }
    }

    private func addApps(_ newApps: [AppItem]) {
        folder.apps.append(contentsOf: newApps)
        Haptics.tap()
        Task { await fetchMissingIcons() }
    }

    /// Tải icon thật cho các app chưa có, cache vào App Group,
    /// xong cập nhật lại model để widget render được.
    private func fetchMissingIcons() async {
        for app in folder.apps where app.iconFileName == nil {
            if let fileName = await IconStore.fetchIcon(for: app),
               let index = folder.apps.firstIndex(where: { $0.id == app.id }) {
                folder.apps[index].iconFileName = fileName
            }
        }
    }

    private func testLaunch(_ app: AppItem) {
        Haptics.tap()
        if !app.urlScheme.isEmpty, let url = URL(string: app.urlScheme),
           UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else if let store = app.appStoreURL, let url = URL(string: store) {
            UIApplication.shared.open(url)
        } else if let url = app.url {
            UIApplication.shared.open(url)
        }
    }
}
