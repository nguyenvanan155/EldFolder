import SwiftUI
import UIKit
import WidgetKit

/// Ô icon của một app đích: icon thật đã cache nếu có,
/// không thì ô màu + SF Symbol / chữ cái đầu.
struct AppIconView: View {
    let app: AppItem
    var size: CGFloat = 44
    var cornerStyle: CornerStyle = .rounded

    var style: FolderStyle? = nil
    @Environment(\.colorScheme) private var scheme
    private var variant: IconVariant? {
        let mode = style?.iconAppearance ?? "default"
        let dark = mode == "dark" || (mode == "default" && scheme == .dark)
        return dark ? app.custom?.dark ?? app.custom?.light : app.custom?.light
    }
    private var tile: PackTile? {
        if let variant { return variant.tile }
        return style?.design.pack?.tile(app)
    }

    private var bundledIcon: UIImage? {
        guard let url = IconStore.bundledURL(app) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    var body: some View {
        let radius = cornerStyle.radius(for: size)
        Group {
            if let tile {
                let ink = Color(hex:tile.ink)
                RoundedRectangle(cornerRadius:radius)
                    .fill(Color(hex:tile.color).gradient)
                    .overlay {
                        if !tile.symbol.isEmpty, UIImage(systemName:tile.symbol) != nil {
                            Image(systemName:tile.symbol).font(.system(size:size*0.46,weight:.medium))
                        } else {
                            Text(app.initial).font(.system(size:size*0.5,weight:.bold,design:.rounded))
                        }
                    }.foregroundStyle(ink)
                    .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(ink.opacity(0.19)))
            } else if let image = variant?.photo.flatMap({ UIImage(data:$0) })
                ?? IconStore.loadImage(fileName: app.iconFileName)
                ?? bundledIcon {

                Image(uiImage: image)
                    .resizable()
                    .widgetAccentedRenderingMode(.fullColor)
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: radius)
                    .fill(app.color.gradient)
                    .overlay {
                        if app.symbol.isEmpty || UIImage(systemName: app.symbol) == nil {
                            Text(app.initial)
                                .font(.system(size: size * 0.45, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            Image(systemName: app.symbol)
                                .font(.system(size: size * 0.42, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

/// Icon đại diện thư mục theo FolderStyle (danh sách + xem trước).
struct FolderIconView: View {
    let folder: Folder
    var size: CGFloat = 48

    var body: some View {
        let style = folder.style
        let radius = style.cornerStyle.radius(for: size)
        Group {
            switch style.iconKind {
            case .customImage:
                if let image = IconStore.loadImage(fileName: style.customImageFileName) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    gradientTile(radius: radius) {
                        Image(systemName: "photo").foregroundStyle(.white)
                    }
                }
            case .emoji:
                gradientTile(radius: radius) {
                    Text(style.emoji).font(.system(size: size * 0.52))
                }
            case .gradient:
                gradientTile(radius: radius) { EmptyView() }
            case .sfSymbol:
                gradientTile(radius: radius) {
                    Image(systemName: UIImage(systemName: style.symbolName) == nil
                          ? "folder.fill" : style.symbolName)
                        .font(.system(size: size * 0.44, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius))
    }

    private func gradientTile<Content: View>(radius: CGFloat,
                                             @ViewBuilder content: () -> Content) -> some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(folder.style.gradient)
            .overlay { content() }
    }
}
