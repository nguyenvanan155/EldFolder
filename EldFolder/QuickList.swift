import SwiftUI
import PhotosUI
import Vision

extension AppItem {
    var launchKey: String { (bundleID ?? name) + "|" + urlScheme }
}

private enum ReadApps {
    struct Hit {
        let app:AppItem
        let x:Double
        let y:Double
        let side:Double
        let score:Int
    }
    // Compare 8x8 RGB samples. Ignore the four rounded corners.
    static func raster(_ image:UIImage, width:Int, height:Int) -> [UInt8] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width:width,height:height)
        let small = UIGraphicsImageRenderer(size:size,format:format).image { context in
            context.cgContext.interpolationQuality = .high
            image.draw(in:CGRect(origin:.zero,size:size))
        }
        var bytes = [UInt8](repeating:0,count:width*height*4)
        bytes.withUnsafeMutableBytes { buffer in
            let ctx = CGContext(data:buffer.baseAddress,width:width,height:height,bitsPerComponent:8,
                                bytesPerRow:width*4,space:CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
            if let cg = small.cgImage { ctx?.draw(cg,in:CGRect(origin:.zero,size:size)) }
        }
        return bytes
    }
    static func icons(_ image:UIImage) -> [AppItem] {
        var ids = Set<String>()
        let templates:[(AppItem,[UInt8])] = AppCatalog.all.compactMap { entry in
            let item = entry.makeAppItem()
            guard let path = IconStore.bundledURL(item)?.path, ids.insert(path).inserted,
                  let icon = UIImage(contentsOfFile:path) else { return nil }
            return (item,raster(icon,width:8,height:8))
        }
        var best = [String:Hit]()
        let points = [27,36,18,45,13,50,22,41] + (0..<64).filter { ![0,7,56,63,27,36,18,45,13,50,22,41].contains($0) }
        let ratio = image.size.height / max(1,image.size.width)
        guard ratio > 0.3 && ratio < 4 else { return [] }
        for w in [50,56,64,68,72,80,88,96,108,120] {
            if Task.isCancelled { return [] }
            let h = Int((CGFloat(w)*ratio).rounded())
            let pixels = raster(image,width:w*2,height:h*2)
            let offsets = points.map { (($0/8)*w + $0%8)*4 }
            for phase in 0..<4 {
                var screen = [UInt8](repeating:0,count:w*h*4)
                for y in 0..<h-1 {
                    for x in 0..<w-1 {
                        let i = ((2*y+phase/2)*2*w + x*2 + phase%2)*4
                        for c in 0..<3 {
                            let a = Int(pixels[i+c]) + Int(pixels[i+4+c])
                            let b = Int(pixels[i+8*w+c]) + Int(pixels[i+8*w+4+c])
                            screen[(y*w+x)*4+c] = UInt8((a+b)/4)
                        }
                    }
                }
                for (app,t) in templates {
                    let key = app.launchKey
                    var limit = best[key]?.score ?? (35*35*180)
                    for y in 0..<h-8 {
                        for x in 0..<w-8 {
                            let start = (y*w+x)*4
                            var score = 0
                            for p in points.indices {
                                let i = start + offsets[p], j = points[p]*4
                                let a = Int(screen[i])-Int(t[j])
                                let b = Int(screen[i+1])-Int(t[j+1])
                                let c = Int(screen[i+2])-Int(t[j+2])
                                score += a*a + b*b + c*c
                                if score >= limit { break }
                            }
                            if score < limit {
                                limit = score
                                best[key] = Hit(app:app,x:Double(x+4)/Double(w),y:Double(y+4)/Double(w),
                                                side:8/Double(w),score:score)
                            }
                        }
                    }
                }
            }
        }
        var chosen = [Hit]()
        for hit in best.values.sorted(by:{$0.score < $1.score}) {
            if chosen.contains(where:{ max(abs($0.x-hit.x),abs($0.y-hit.y)) < max($0.side,hit.side)*0.63 }) { continue }
            chosen.append(hit)
        }
        var ordered = [AppItem]()
        while let first = chosen.min(by:{$0.y < $1.y}) {
            let threshold = first.y + first.side*0.45
            ordered += chosen.filter { $0.y < threshold }.sorted { $0.x < $1.x }.map(\.app)
            chosen.removeAll { $0.y < threshold }
        }
        return ordered
    }
    static func scan(_ data:Data) -> (String,[AppItem]) {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.automaticallyDetectsLanguage = true
        try? VNImageRequestHandler(data:data,options:[:]).perform([request])
        let labels = request.results?.compactMap { $0.topCandidates(1).first?.string } ?? []
        let matches = UIImage(data:data).map { icons($0) } ?? []
        return (labels.joined(separator:"\n"),matches)
    }
    static func clean(_ input:String) -> String {
        input.folding(options:[.diacriticInsensitive,.caseInsensitive],locale:Locale(identifier:"vi_VN"))
            .lowercased().split(whereSeparator:{ !$0.isLetter && !$0.isNumber }).joined(separator:" ")
    }
    static func match(_ text:String, library:[AppItem]) -> ([AppItem],[String]) {
        var index = [String:AppItem]()
        for app in library + AppCatalog.all.map({$0.makeAppItem()}) where !app.isSpacer {
            let key = clean(app.name)
            if index[key] == nil { index[key] = app }
            if let bid = app.bundleID { index[clean(bid)] = app }
        }
        for (alias,key) in ["fb":"facebook","yt":"youtube","ig":"instagram","mess":"messenger","chat gpt":"chatgpt","tik tok":"tiktok","twitter":"x","tele":"telegram"] {
            if index[alias] == nil { index[alias] = index[key] }
        }
        var matches = [AppItem](), unknown = [String]()
        for line in text.prefix(12000).components(separatedBy:CharacterSet(charactersIn:",;\n|•")) {
            let words = clean(line).split(separator:" ")
            var i = 0, rest = [String]()
            while i < words.count {
                var end = min(words.count,i+8)
                while end > i {
                    let key = words[i..<end].joined(separator:" ")
                    if let app = index[key] {
                        matches.append(app)
                        break
                    }
                    end -= 1
                }
                if end == i { rest.append(String(words[i])); i += 1 } else { i = end }
            }
            let value = rest.joined(separator:" ")
            if value.count >= 2 && value.count < 70 && !unknown.contains(value) { unknown.append(value) }
        }
        return (matches,unknown)
    }
}

struct QuickList: View {
    let library: [AppItem]
    let existing: [AppItem]
    let add: ([AppItem])->Void
    @Environment(\.dismiss) private var close
    @State private var photo: PhotosPickerItem?
    @State private var text = ""
    @State private var suggestions = [AppItem]()
    @State private var icons = [AppItem]()
    @State private var unknown = [String]()
    @State private var checked = Set<String>()
    @State private var busy = false
    @State private var message = ""
    @State private var storeQuery = ""
    @State private var store = false
    @State private var extra = [AppItem]()
    private func review() {
        let (items,missing) = ReadApps.match(text,library:extra + library)
        var seen = Set(existing.map(\.launchKey))
        suggestions = (icons + items + extra).filter { seen.insert($0.launchKey).inserted }
        unknown = missing
        checked = Set(suggestions.map(\.launchKey))
        message = suggestions.isEmpty ? "Chưa thấy app mới. Các app đã có được bỏ qua." : "Kiểm tra gợi ý trước khi thêm, nhất là khi ảnh không hiện tên."
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    PhotosPicker(selection:$photo,matching:.images) {
                        Label("Đọc ảnh màn hình",systemImage:"text.viewfinder")
                    }.disabled(busy)
                    if busy { ProgressView("Đang đọc trên iPhone…") }
                    TextEditor(text:$text).frame(minHeight:82).disabled(busy)
                    Button("Đọc danh sách",systemImage:"sparkles") { review() }.disabled(busy)
                    if !icons.isEmpty {
                        Button("Bỏ \(icons.count) gợi ý từ hình icon") { icons = []; review() }
                    }
                } header: { Text("Ảnh hoặc danh sách") } footer: {
                    Text("Dán tên, cách nhau bằng dấu phẩy hoặc xuống dòng. Ảnh được đọc trên máy bằng Vision và so khớp icon gốc. Chỉ tìm trên App Store khi bạn chọn một tên.")
                }
                if !message.isEmpty { Text(message).font(.caption).foregroundStyle(.secondary) }
                ForEach(suggestions,id:\.launchKey) { app in
                    Button {
                        if !checked.insert(app.launchKey).inserted { checked.remove(app.launchKey) }
                    } label: {
                        HStack {
                            AppIconView(app:app,size:36)
                            Text(app.name).foregroundStyle(.primary)
                            Spacer()
                            Image(systemName:checked.contains(app.launchKey) ? "checkmark.circle.fill":"circle")
                        }
                    }
                }
                if !unknown.isEmpty {
                    Section("Tìm thêm trên App Store") {
                        ForEach(unknown.prefix(40),id:\.self) { name in
                            Button(name,systemImage:"magnifyingglass") { storeQuery = name; store = true }
                        }
                    }
                }
            }.scrollDismissesKeyboard(.immediately)
            .navigationTitle("AI App List").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Hủy") { close() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Thêm \(checked.count)") {
                        add(suggestions.filter { checked.contains($0.launchKey) })
                        close()
                    }.disabled(checked.isEmpty || busy)
                }
            }
            .sheet(isPresented:$store) {
                AppStoreSearchView(seed:storeQuery) { items in
                    let skipped = Set(suggestions.map(\.launchKey)).subtracting(checked)
                    extra += items
                    store = false
                    review()
                    checked.subtract(skipped)
                    unknown.removeAll { $0 == storeQuery }
                }
            }
            .onChange(of:photo) { _, item in
                guard let item else { return }
                busy = true
                Task {
                    defer { busy = false; photo = nil }
                    guard let data = try? await item.loadTransferable(type:Data.self) else { message = "Không đọc được ảnh."; return }
                    let result = await Task.detached(priority:.userInitiated) { ReadApps.scan(data) }.value
                    text = result.0
                    icons = result.1
                    review()
                }
            }
        }
    }
}
