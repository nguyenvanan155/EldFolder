import SwiftUI
import WidgetKit

struct IconPack: Codable, Hashable {
    var name: String
    var palette: [String]
    var ink: String
    var symbols: [String:String]

    var valid: Bool {
        !name.isEmpty && name.count <= 40 && (1...24).contains(palette.count) &&
        (palette + [ink]).allSatisfy { $0.count == 6 && $0.allSatisfy(\.isHexDigit) } &&
        symbols.count <= 600 && symbols.values.allSatisfy { $0.count <= 80 }
    }
    func tile(_ app: AppItem) -> PackTile {
        let key = app.artID ?? app.name
        let index = key.utf8.reduce(0) { $0 + Int($1) } % max(1,palette.count)
        return PackTile(symbol:symbols[key] ?? app.symbol,
                        color:palette.isEmpty ? "222222" : palette[index], ink:ink)
    }
}
struct PackTile: Codable, Hashable {
    var symbol: String
    var color: String
    var ink: String
}
struct IconVariant: Codable, Hashable {
    var photo: Data?
    var tile: PackTile?
    var original: Bool?
}
struct CustomIcons: Codable, Hashable {
    var storeID: String?
    var light: IconVariant?
    var dark: IconVariant?
}
struct GridDimensions: Codable, Hashable {
    var rows: Int
    var columns: Int
}
struct WidgetDesign: Codable, Hashable {
    var layouts: [String:GridDimensions] = [:]
    var pack: IconPack?
    var glass = false
    var wallpaper: Data?
    var position = 0.5
    var blur = 0.055

    func grid(_ size: Int, fallback: GridSize = .auto) -> GridDimensions {
        let family: WidgetFamily = size == 0 ? .systemSmall : size == 1 ? .systemMedium : .systemLarge
        guard let value = layouts[String(size)] else {
            return GridDimensions(rows:fallback.rows(for:family),columns:fallback.columns(for:family))
        }
        return GridDimensions(rows:min(7,max(1,value.rows)),columns:min(7,max(1,value.columns)))
    }
}

struct GlassPanel: View {
    let design: WidgetDesign
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let shape = RoundedRectangle(cornerRadius:min(32,min(w,h)*0.16),style:.continuous)
            ZStack {
                if let data = design.wallpaper, let image = UIImage(data:data) {
                    let scale = max(w/image.size.width,h/image.size.height) * 1.12
                    let height = image.size.height * scale
                    Image(uiImage:image).resizable()
                        .frame(width:image.size.width * scale,height:height)
                        .blur(radius:min(w,h)*min(0.18,max(0,design.blur)),opaque:true)
                        .offset(y:(height-h)*(0.5-min(1,max(0,design.position)))*0.89)
                        .frame(width:w,height:h).clipped()
                } else {
                    Rectangle().fill(.ultraThinMaterial)
                }
                LinearGradient(colors:[.white.opacity(0.22),.white.opacity(0.035),.black.opacity(0.09)],
                               startPoint:.topLeading,endPoint:.bottomTrailing)
                    .glassEffect(.clear,in:shape)
                shape.strokeBorder(LinearGradient(colors:[.white.opacity(0.62),.white.opacity(0.06),.white.opacity(0.32)],
                                                 startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
            }.frame(width:w,height:h).clipShape(shape)
        }.allowsHitTesting(false)
    }
}
