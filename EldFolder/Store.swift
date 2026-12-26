import SwiftUI

private struct StoreRow: Decodable, Identifiable {
    let trackId: Int
    let trackName: String
    let bundleId: String?
    let artworkUrl512: String?
    let artworkUrl100: String?
    let trackViewUrl: String?
    var id: Int { trackId }
    var item: AppItem {
        let known = AppCatalog.entry(bundleID:bundleId)
        return AppItem(name:trackName,urlScheme:known?.urlScheme ?? "",bundleID:bundleId,
                       trackID:trackId,appStoreURL:trackViewUrl,artworkURL:artworkUrl512 ?? artworkUrl100,
                       symbol:known?.symbol ?? "",colorHex:known?.colorHex ?? "#4775FF")
    }
}
private struct SearchPage: Decodable { let results: [StoreRow] }

struct AppStoreSearchView: View {
    var seed: String = ""
    let onAdd: ([AppItem])->Void
    @Environment(\.dismiss) private var dismiss
    @State private var studio: AppItem?
    @State private var term = ""
    @State private var list: [StoreRow] = []
    @State private var loading = false
    @State private var message = ""
    @State private var revision = 0
    @AppStorage("store.region") private var region = "vn"
    @State private var testResult = ""
    private var query: String { term.trimmingCharacters(in:.whitespacesAndNewlines) }
    private var requestID: String { "\(region)|\(query)|\(revision)" }

    var body: some View {
        NavigationStack {
            VStack(spacing:8) {
                HStack {
                    Image(systemName:"magnifyingglass")
                    TextField("Tên app, ID hoặc link App Store",text:$term)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                        .submitLabel(.search).onSubmit { revision += 1 }
                    if !term.isEmpty { Button {term = ""} label:{Image(systemName:"xmark.circle.fill")} }
                }.padding(12).background(.quaternary,in:RoundedRectangle(cornerRadius:14)).padding(.horizontal)
                if !testResult.isEmpty { Text(testResult).font(.caption).foregroundStyle(.secondary) }
                List(list) { result in
                    HStack(spacing:10) {
                        AsyncImage(url:URL(string:result.artworkUrl100 ?? "")) { image in
                            image.resizable().scaledToFit()
                        } placeholder: { Color.secondary.opacity(0.12) }
                        .frame(width:50,height:50).clipShape(RoundedRectangle(cornerRadius:12))
                        VStack(alignment:.leading,spacing:4) {
                            Text(result.trackName).lineLimit(2).font(.subheadline.bold())
                            Text(result.bundleId ?? "Thiếu Bundle ID").font(.caption2).foregroundStyle(.secondary).textSelection(.enabled)
                            if let id = result.bundleId, validBundle(id) {
                                Button("Mở thử") { testResult = LaunchCheck.request(id,from:"App") }
                                    .font(.caption.bold()).buttonStyle(.borderless)
                            }
                        }
                        Spacer(minLength:0)
                        Button { studio = result.item } label: { Image(systemName:"pencil.circle").font(.title2) }
                            .buttonStyle(.borderless).accessibilityLabel("Sửa rồi thêm")

                        Button {
                            let item = result.item
                            onAdd([item])
                            Haptics.tap()
                        } label: { Image(systemName:"plus.circle.fill").font(.title2) }
                            .buttonStyle(.borderless).accessibilityLabel("Thêm " + result.trackName)
                    }
                }.listStyle(.plain).scrollDismissesKeyboard(.immediately)
                .overlay {
                    if loading { ProgressView() }
                    else if list.isEmpty {
                        VStack(spacing:12) {
                            Image(systemName:"magnifyingglass").font(.largeTitle)
                            Text(message.isEmpty ? "Tìm ứng dụng trên App Store" : message).multilineTextAlignment(.center)
                            if !query.isEmpty { Button("Tìm lại") { revision += 1 } }
                        }.padding()
                    }
                }
            }
            .navigationTitle("App Store").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Đóng") { dismiss() } }
                ToolbarItem(placement:.topBarTrailing) {
                    Menu(region.uppercased()) {
                        Picker("Cửa hàng",selection:$region) {
                            Text("Việt Nam").tag("vn")
                            Text("United States").tag("us")
                            Text("Singapore").tag("sg")
                            Text("Japan").tag("jp")
                        }
                    }
                }
            }
            .sheet(item:$studio) { source in
                AppStudio(draft:source) { item in onAdd([item]) }
            }
            .onAppear { if term.isEmpty { term = seed } }
            .task(id:requestID) { await search() }
        }
    }
    @MainActor private func search() async {
        let value = query
        list = []
        message = ""
        testResult = ""
        loading = !value.isEmpty
        guard !value.isEmpty else { return }
        do {
            try await Task.sleep(for:.milliseconds(500))
            var id = value.allSatisfy(\.isNumber) ? value : ""
            if let link = URL(string:value), link.host == "apps.apple.com",
               link.lastPathComponent.hasPrefix("id") {
                id = String(link.lastPathComponent.dropFirst(2).prefix(while: { $0.isNumber }))
            }
            var url = URLComponents(string:"https://itunes.apple.com/" + (id.isEmpty ? "search" : "lookup"))!
            url.queryItems = [.init(name:id.isEmpty ? "term":"id",value:id.isEmpty ? value : id),
                              .init(name:"entity",value:"software"),.init(name:"country",value:region),.init(name:"limit",value:"30")]
            guard let endpoint = url.url else { throw URLError(.badURL) }
            let (data,response) = try await URLSession.shared.data(for:URLRequest(url:endpoint,timeoutInterval:15))
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {throw URLError(.badServerResponse)}
            list = try JSONDecoder().decode(SearchPage.self,from:data).results
            message = "Không có kết quả. Hãy đổi cửa hàng ở góc trên."
        } catch {
            if Task.isCancelled { return }
            message = "Không truy cập được App Store. Vui lòng thử lại."
        }
        if !Task.isCancelled { loading = false }
    }
}
