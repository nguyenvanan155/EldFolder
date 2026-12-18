import PhotosUI
import SwiftUI
import UIKit

struct AddAppsView: View {
    @Environment(\.dismiss) private var dismiss
    let onAdd: ([AppItem]) -> Void

    var body: some View {
        TabView {
            InstalledScanView(onAdd: finish)
                .tabItem { Label("addApps.installed", systemImage: "iphone") }
            AppStoreSearchView(onAdd: finish)
                .tabItem { Label("addApps.appStore", systemImage: "magnifyingglass") }
            ManualAddView(onAdd: finish)
                .tabItem { Label("addApps.manual", systemImage: "link") }
        }
    }

    private func finish(_ apps: [AppItem]) {
        onAdd(apps)
        dismiss()
    }
}

// MARK: - a) Quét app đã cài từ danh mục đóng gói

private enum InstallState { case installed, notInstalled, unknown }

struct InstalledScanView: View {
    let onAdd: ([AppItem]) -> Void
    @State private var search = ""
    @State private var selected: Set<String> = []
    @State private var refreshID = UUID()

    private var declaredSchemes: Set<String> {
        Set((Bundle.main.object(forInfoDictionaryKey: "LSApplicationQueriesSchemes")
             as? [String]) ?? [])
    }

    private func state(for entry: CatalogEntry) -> InstallState {
        guard declaredSchemes.contains(entry.schemeName),
              let url = URL(string: entry.urlScheme) else { return .unknown }
        return UIApplication.shared.canOpenURL(url) ? .installed : .notInstalled
    }

    private var filtered: [CatalogEntry] {
        let base = search.isEmpty ? AppCatalog.all
            : AppCatalog.all.filter { $0.name.localizedCaseInsensitiveContains(search) }
        // App đã cài lên đầu
        return base.sorted {
            (state(for: $0) == .installed ? 0 : 1) < (state(for: $1) == .installed ? 0 : 1)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(filtered) { entry in
                        row(entry)
                    }
                } footer: {
                    Text("addApps.scanHint")
                }
            }
            .id(refreshID)
            .searchable(text: $search, prompt: Text("addApps.search"))
            .navigationTitle("addApps.installed")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        refreshID = UUID()
                        Haptics.tap()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button(String(format: String(localized: "addApps.addSelected"),
                                  selected.count)) {
                        let picked = AppCatalog.all
                            .filter { selected.contains($0.id) }
                            .map { $0.makeAppItem() }
                        onAdd(picked)
                    }
                    .disabled(selected.isEmpty)
                    .font(.headline)
                }
            }
        }
    }

    private func row(_ entry: CatalogEntry) -> some View {
        let installState = state(for: entry)
        return Button {
            if selected.contains(entry.id) {
                selected.remove(entry.id)
            } else {
                selected.insert(entry.id)
            }
        } label: {
            HStack(spacing: 12) {
                AppIconView(app: entry.makeAppItem(), size: 38)
                VStack(alignment: .leading) {
                    Text(entry.name).foregroundStyle(.primary)
                    Text(entry.urlScheme)
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                badge(installState)
                Image(systemName: selected.contains(entry.id)
                      ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected.contains(entry.id)
                                     ? Color.accentColor : .secondary)
            }
        }
    }

    @ViewBuilder
    private func badge(_ state: InstallState) -> some View {
        switch state {
        case .installed:
            Text("addApps.installedBadge")
                .font(.caption2).foregroundStyle(.green)
        case .notInstalled:
            Text("addApps.notInstalledBadge")
                .font(.caption2).foregroundStyle(.secondary)
        case .unknown:
            Text("addApps.unknownBadge")
                .font(.caption2).foregroundStyle(.orange)
        }
    }
}

// MARK: - b) Tìm trên App Store (iTunes Search API)

private struct ITunesResult: Decodable, Identifiable {
    let trackId: Int
    let trackName: String
    let bundleId: String?
    let artworkUrl512: String?
    let artworkUrl100: String?
    let trackViewUrl: String?

    var id: Int { trackId }
    var artwork: String? { artworkUrl512 ?? artworkUrl100 }
}

private struct ITunesSearchResponse: Decodable {
    let results: [ITunesResult]
}

struct AppStoreSearchView: View {
    let onAdd: ([AppItem]) -> Void
    @State private var query = ""
    @State private var results: [ITunesResult] = []
    @State private var isLoading = false
    @State private var picked: ITunesResult?
    @State private var schemeText = ""

    var body: some View {
        NavigationStack {
            List(results) { result in
                Button {
                    picked = result
                    // Điền sẵn scheme nếu danh mục có app này
                    schemeText = AppCatalog.entry(bundleID: result.bundleId)?.urlScheme ?? ""
                } label: {
                    HStack(spacing: 12) {
                        AsyncImage(url: URL(string: result.artwork ?? "")) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            RoundedRectangle(cornerRadius: 9)
                                .fill(Color.secondary.opacity(0.2))
                        }
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                        Text(result.trackName).foregroundStyle(.primary)
                    }
                }
            }
            .overlay {
                if isLoading { ProgressView() }
            }
            .searchable(text: $query, prompt: Text("addApps.storeSearchPlaceholder"))
            .onSubmit(of: .search) { Task { await search() } }
            .navigationTitle("addApps.appStore")
            .sheet(item: $picked) { result in
                NavigationStack {
                    Form {
                        Section {
                            HStack(spacing: 12) {
                                AsyncImage(url: URL(string: result.artwork ?? "")) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.secondary.opacity(0.2))
                                }
                                .frame(width: 56, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                Text(result.trackName).font(.headline)
                            }
                        }
                        Section {
                            TextField("addApps.scheme", text: $schemeText)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } footer: {
                            Text("addApps.schemeHint")
                        }
                    }
                    .navigationTitle(result.trackName)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("common.cancel") { picked = nil }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("common.add") {
                                let catalog = AppCatalog.entry(bundleID: result.bundleId)
                                onAdd([AppItem(
                                    name: result.trackName,
                                    urlScheme: schemeText.trimmingCharacters(in: .whitespaces),
                                    bundleID: result.bundleId,
                                    trackID: result.trackId,
                                    appStoreURL: result.trackViewUrl,
                                    artworkURL: result.artwork,
                                    symbol: catalog?.symbol ?? "",
                                    colorHex: catalog?.colorHex ?? "#5B5BD6")])
                                picked = nil
                            }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }

    private func search() async {
        let term = query.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }

        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "software"),
            URLQueryItem(name: "country",
                         value: Locale.current.region?.identifier ?? "US"),
            URLQueryItem(name: "limit", value: "30"),
        ]
        guard let url = components?.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let decoded = try? JSONDecoder().decode(ITunesSearchResponse.self, from: data)
        else { return }
        results = decoded.results
    }
}

// MARK: - c) Thêm thủ công

struct ManualAddView: View {
    let onAdd: ([AppItem]) -> Void
    @State private var name = ""
    @State private var scheme = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var iconImage: UIImage?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("manual.name", text: $name)
                    TextField("manual.scheme", text: $scheme)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        HStack {
                            Label("manual.chooseIcon", systemImage: "photo.on.rectangle")
                            Spacer()
                            if let iconImage {
                                Image(uiImage: iconImage)
                                    .resizable().scaledToFill()
                                    .frame(width: 36, height: 36)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                } footer: {
                    Text("manual.hint")
                }
            }
            .navigationTitle("addApps.manual")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.add") {
                        var item = AppItem(
                            name: name.trimmingCharacters(in: .whitespaces),
                            urlScheme: scheme.trimmingCharacters(in: .whitespaces))
                        if let iconImage {
                            let fileName = "app-\(item.id).png"
                            if IconStore.save(image: iconImage.centerCroppedSquare(),
                                              fileName: fileName) != nil {
                                item.iconFileName = fileName
                            }
                        }
                        onAdd([item])
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty
                              || scheme.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        iconImage = UIImage(data: data)
                    }
                }
            }
        }
    }
}
