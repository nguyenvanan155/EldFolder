import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Cấu hình widget (giữ lâu widget → Sửa widget)

enum GridSizeOption: String, AppEnum {
    case auto, twoByTwo, threeByThree, fourByFour, threeBySeven, sixBySix

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "widget.gridSize"
    static var caseDisplayRepresentations: [GridSizeOption: DisplayRepresentation] = [
        .auto: "grid.auto",
        .twoByTwo: "2×2",
        .threeByThree: "3×3",
        .fourByFour: "4×4",
        .threeBySeven: "3×7",
        .sixBySix: "6×6",
    ]

    var gridSize: GridSize {
        switch self {
        case .auto: return .auto
        case .twoByTwo: return .twoByTwo
        case .threeByThree: return .threeByThree
        case .fourByFour: return .fourByFour
        case .threeBySeven: return .threeBySeven
        case .sixBySix: return .sixBySix
        }
    }
}

struct SelectFolderIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "widget.folder"
    static var description = IntentDescription("widget.description")

    @Parameter(title: "Thư mục")
    var folder: FolderEntity?

    @Parameter(title: "Mã FX2 (tùy chọn)") var folderCode: String?

    // Preserve configurations saved by version 0.7.
    @Parameter(title:"Trang cũ", default:0) var presetPage: Int

    @Parameter(title: "widget.gridSize", default: .auto)
    var gridSize: GridSizeOption

    /// Lưới tùy chỉnh: đặt > 0 để ghi đè cỡ lưới ở trên.
    @Parameter(title: "widget.customColumns", default: 0)
    var customColumns: Int

    @Parameter(title: "widget.customRows", default: 0)
    var customRows: Int

    static var parameterSummary: some ParameterSummary {
        Summary {
            \.$folder
            \.$folderCode
            \.$gridSize
            \.$customColumns
            \.$customRows
        }
    }
}

// MARK: - Timeline (tĩnh, chỉ nạp lại khi dữ liệu đổi)

struct FolderEntry: TimelineEntry {
    let date: Date
    let folder: Folder
    let gridSize: GridSize
    var customColumns: Int = 0
    var customRows: Int = 0
    var actions: [SystemShortcut?] = []
    var invalid = false
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> FolderEntry {
        FolderEntry(date: .now, folder: Personal.initial ?? .sample, gridSize: .auto)
    }

    func snapshot(for configuration: SelectFolderIntent, in context: Context) async -> FolderEntry {
        await entryWithIcons(for: configuration, family:context.family)
    }

    func timeline(for configuration: SelectFolderIntent, in context: Context) async -> Timeline<FolderEntry> {
        // App chính gọi reloadAllTimelines() sau mỗi lần lưu;
        // hẹn làm mới sau 1 giờ làm lưới an toàn nếu lỡ mất reload.
        Timeline(entries: [await entryWithIcons(for: configuration, family:context.family)],
                 policy: .after(Date().addingTimeInterval(3600)))
    }

    /// Widget tự tải icon thật nếu App Group không đồng bộ được
    /// với app chính (ký sideload hay mất App Group).
    private func entryWithIcons(for configuration: SelectFolderIntent, family:WidgetFamily) async -> FolderEntry {
        var result = entry(for:configuration, family:family)
        var folder = result.folder
        var changed = false
        let pending = folder.apps.prefix(49).filter { !$0.isSpacer && !IconStore.hasBundled($0) && !IconStore.fileExists(fileName: $0.iconFileName) }
        await withTaskGroup(of: (String,String?).self) { group in
            for app in pending {
                group.addTask { (app.id, await IconStore.fetchIcon(for: app)) }
            }
            for await (id,file) in group {
                if let file, let i = folder.apps.firstIndex(where: { $0.id == id }) {
                    folder.apps[i].iconFileName = file
                    changed = true
                }
            }
        }
        if changed {
            result = FolderEntry(date: result.date, folder: folder,
                                 gridSize: result.gridSize,
                                 customColumns: result.customColumns,
                                 customRows: result.customRows)
        }
        return result
    }

    private func entry(for configuration: SelectFolderIntent, family:WidgetFamily) -> FolderEntry {
        let choice = configuration.folder
        let code = configuration.folderCode?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        let id = choice?.id ?? ""
        let legacy = !id.hasPrefix("fx:")
        let pagePrefix = FolderEntity.pagePrefix
        let folder: Folder?
        if id.hasPrefix(pagePrefix) || (legacy && configuration.presetPage > 0) {
            let requested = Int(id.dropFirst(pagePrefix.count)) ?? (max(1,configuration.presetPage)-1)
            let page = min(max(requested,0),max(0,(Personal.items.count-1)/54))
            let start = page*54 + (family == .systemMedium ? 36 : 0)
            let limit = family == .systemMedium ? 18 : 36
            var source = Personal.folder
            source.apps = Array(source.apps.dropFirst(start).prefix(limit))
            folder = source
        } else if id == FolderEntity.codeID || (legacy && !code.isEmpty) {
            folder = FolderCode.decode(code)
        } else if let choice {
            let shared = FolderStore.isAppGroupAvailable && FolderStore.hasSavedFolders
                ? FolderStore.load().first(where:{$0.id == choice.folderID}) : nil
            if let shared {
                folder = shared
            } else if let value = choice.snapshot {
                folder = FolderCode.decode(value)
            } else if choice.folderID == Personal.folderID && !FolderStore.hasSavedFolders {
                folder = Personal.initial
            } else if choice.folderID == "default" && !FolderStore.hasSavedFolders {
                folder = .sample
            } else {
                folder = FolderStore.load().first(where:{$0.id == choice.folderID})
            }
        } else {
            folder = FolderQuery.choices().first ?? Personal.initial
        }
        guard let folder else {
            return FolderEntry(date:.now, folder:Folder(name:""), gridSize:.auto, invalid:true)
        }
        let grid = configuration.gridSize.gridSize
        return FolderEntry(date:.now,folder:folder,gridSize:grid == .auto ? FolderStore.loadSettings().defaultGridSize : grid,
                           customColumns:configuration.customColumns,customRows:configuration.customRows)
    }
}

// MARK: - Giao diện

struct FolderWidgetView: View {
    @Environment(\.displayScale) private var displayScale
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: FolderEntry

    var body: some View {
        GeometryReader { geo in
            let isAccessory = family == .accessoryRectangular || family == .accessoryCircular
            let familyIndex = family == .systemSmall ? 0 : family == .systemMedium ? 1 : 2
            let layout = entry.folder.style.design.grid(familyIndex,fallback:entry.gridSize)
            let columns = entry.customColumns > 0 && !isAccessory
                ? min(max(entry.customColumns, 1), 7)
                : (isAccessory || !entry.actions.isEmpty ? entry.gridSize.columns(for:family) : layout.columns)
            let rows = entry.customRows > 0 && !isAccessory
                ? min(max(entry.customRows, 1), 7)
                : (isAccessory || !entry.actions.isEmpty ? entry.gridSize.rows(for:family) : layout.rows)
            let spacing: CGFloat = isAccessory ? 3 : 6
            let inset: CGFloat = isAccessory ? 4 : 20 // lề hai phía, vì đã tắt content margins
            let rawCell = min(
                (geo.size.width - inset - spacing * CGFloat(columns - 1)) / CGFloat(columns),
                (geo.size.height - inset - spacing * CGFloat(rows - 1)) / CGFloat(rows)
            )
            let cell = floor(rawCell * displayScale) / displayScale
            let apps = Array(entry.folder.apps.prefix(columns * rows))

            VStack(spacing:0) {
                Spacer(minLength: 0)
                if entry.invalid { Text("Chọn lại thư mục hoặc chọn Dùng mã đã dán và nhập mã FX2.").font(.caption).padding() } else if apps.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: spacing) {
                        ForEach(0..<rows, id: \.self) { row in
                            HStack(spacing: spacing) {
                                ForEach(0..<columns, id: \.self) { column in
                                    let index = row * columns + column
                                    if columns * rows > 1, index == columns * rows - 1, (entry.folder.apps.count > columns * rows || entry.folder.sortOrder == -1),
                                       !isAccessory, entry.actions.isEmpty, let url = URL(string: "eldfolder://folder/" + entry.folder.id) {
                                        Link(destination: url) {
                                            Image(systemName: "ellipsis").font(.headline)
                                                .frame(width: cell, height: cell)
                                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: cell * 0.24))
                                        }
                                    } else if index < apps.count, !apps[index].isSpacer {
                                        cellView(apps[index], size: cell, index: index)
                                    } else if index < apps.count {
                                        Color.clear.frame(width: cell, height: cell)
                                    } else {
                                        Color.clear.frame(width: cell, height: cell)
                                    }
                                }
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background {
                if !isAccessory, entry.folder.style.design.wallpaper != nil {
                    GlassPanel(design:entry.folder.style.design)
                }
            }
        }
        .containerBackground(for: .widget) {
            let style = entry.folder.style
            if family == .accessoryRectangular || family == .accessoryCircular {
                Color.clear
            } else if style.design.wallpaper != nil {
                Color.clear
            } else if style.design.glass {
                GlassPanel(design:style.design).opacity(style.opacity)
            } else if style.backgroundStyle == .transparent || style.transparent {
                if style.frostedTransparent {
                    Color.white.opacity(0.18 * style.opacity)
                } else {
                    Color.clear
                }
            } else {
                ZStack {
                    if style.backgroundStyle == .solid {
                        style.color1
                    } else {
                        style.gradient
                    }
                    if style.brightness != 0 {
                        (style.brightness > 0 ? Color.white : Color.black)
                            .opacity(abs(style.brightness))
                    }
                    if colorScheme == .dark && style.darkenInDarkMode {
                        Color.black.opacity(0.55)
                    } else {
                        (colorScheme == .dark ? Color.black : Color.white)
                            .opacity(contrast == .increased ? 0 : 0.08)
                    }
                }
                .opacity(style.opacity)
            }
        }
    }

    @ViewBuilder
    private func cellView(_ app: AppItem, size: CGFloat, index: Int) -> some View {
        let showName = entry.folder.style.showNames
            && family != .accessoryRectangular && family != .accessoryCircular
        let iconSize = (size * entry.folder.style.iconScale * (showName ? 0.78 : 1) * displayScale).rounded() / displayScale
        let icon = VStack(spacing: 1) {
            AppIconView(app: app, size: iconSize,
                        cornerStyle: entry.folder.style.cornerStyle, style:entry.folder.style)
            if showName {
                Text(app.name)
                    .font(.system(size: max(7, size * 0.16)))
                    .lineLimit(1)
                    .foregroundStyle(.primary)
            }
        }
        .frame(width: size, height: size)

            .accessibilityLabel(app.name)
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(
                        cornerRadius: entry.folder.style.cornerStyle.radius(for: size))
                        .stroke(.primary, lineWidth: 1.5)
                }
            }
        if entry.actions.indices.contains(index), let action = entry.actions[index] {
            Button(intent: RunSystemShortcutIntent(shortcut: action)) { icon }
                .buttonStyle(.plain)
        } else if app.bundleID == "local.folderx.direct", let url = URL(string:"eldfolder://folder/" + entry.folder.id) {
            Link(destination:url) { icon }
        } else if app.needsTarget, let key = app.custom?.resource, let url = URL(string:"eldfolder://target/" + key) {
            Link(destination:url) { icon.overlay(alignment:.bottomTrailing) {
                Image(systemName:"pencil.circle.fill").font(.caption).foregroundStyle(.white,.orange)
            } }
        } else if let id = app.bundleID, useBundle(id, method:app.openingMethod) {
            BundleTile(identifier:id, host:app.openingMethod == .backgroundBundle) { icon }
        } else if let route = app.launchRoute {
            OneTapButton(route: route) { icon }
        } else { icon }
    }

    private var emptyState: some View {
        Link(destination: URL(string: "eldfolder://open")!) {
            VStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                Text("widget.empty")
                    .font(.caption)
            }
            .foregroundStyle(.primary)
            .padding(10)
            .background(.ultraThinMaterial,
                        in: RoundedRectangle(cornerRadius: 14))
        }
    }
}

struct EldFolderWidget: Widget {
    let kind = "EldFolderWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectFolderIntent.self, provider: Provider()) { entry in
            FolderWidgetView(entry: entry)
        }
        .configurationDisplayName("FolderX • Thư mục")
        .description("Chọn thư mục riêng cho từng widget. Chỉ dán mã khi chọn Dùng mã đã dán.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryRectangular, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

@main
struct EldFolderWidgetBundle: WidgetBundle {
    var body: some Widget {
        EldFolderWidget()
        BundleTestWidget()
        DirectGrid()
    }
}
