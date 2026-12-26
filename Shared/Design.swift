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
    var resource: String?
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
    var followScreen: Bool?
    var wallpaperSlot: Int?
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
                    let aligned = design.followScreen == true
                    let lower = design.wallpaperSlot == 1
                    let scale = max(w/image.size.width,h/image.size.height) * (aligned ? 1.155 : 1)
                    let height = image.size.height * scale
                    let target = height * (lower ? 0.624 : 0.295)
                    let offset = aligned ? (height/2-target)+(0.5-design.position)*height*0.25
                                         : (height-h)*(0.5-design.position)
                    Image(uiImage:image).resizable()
                        .widgetAccentedRenderingMode(.fullColor)
                        .frame(width:image.size.width * scale,height:height)
                        .blur(radius:min(w,h)*min(0.15,max(0,design.blur)),opaque:true)
                        .offset(y:max((h-height)/2,min((height-h)/2,offset)))
                        .frame(width:w,height:h).clipped()
                } else {
                    LinearGradient(colors:[Color(hex:"716376"),Color(hex:"3E4659"),Color(hex:"483F47")],
                                   startPoint:.topLeading,endPoint:.bottomTrailing)
                }
                if design.glass {
                    LinearGradient(colors:[.white.opacity(0.18),.white.opacity(0.025),.black.opacity(0.06)],
                                   startPoint:.topLeading,endPoint:.bottomTrailing)
                    shape.strokeBorder(LinearGradient(colors:[.white.opacity(0.50),.white.opacity(0.05),.white.opacity(0.28)],
                                                     startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
                }
            }.frame(width:w,height:h).clipped()
        }.allowsHitTesting(false)
    }
}
