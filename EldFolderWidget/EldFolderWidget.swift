import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Cấu hình widget (giữ lâu widget → Sửa widget)

struct FolderEntity: AppEntity {
    var id: String
    var name: String
    var appsCount: Int = 0

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "widget.folder"
    static var defaultQuery = FolderQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(String(format: String(localized: "folder.appsCount"), appsCount))")
    }
}

struct FolderQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [FolderEntity] {
        let folders = FolderStore.load()
        // Thư mục đã xóa: trả placeholder để màn hình cấu hình
        // không bị trống khó hiểu
        return identifiers.map { id in
            if let folder = folders.first(where: { $0.id == id }) {
                return FolderEntity(id: folder.id, name: folder.name,
                                    appsCount: folder.apps.count)
            }
            return FolderEntity(id: id, name: String(localized: "folders.new"))
        }
    }

    func suggestedEntities() async throws -> [FolderEntity] {
        FolderStore.load().map {
            FolderEntity(id: $0.id, name: $0.name, appsCount: $0.apps.count)
        }
    }

    func defaultResult() async -> FolderEntity? {
        FolderStore.load().first.map {
            FolderEntity(id: $0.id, name: $0.name, appsCount: $0.apps.count)
        }
    }
}

enum GridSizeOption: String, AppEnum {
    case auto, twoByTwo, threeByThree, fourByFour, threeBySeven

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "widget.gridSize"
    static var caseDisplayRepresentations: [GridSizeOption: DisplayRepresentation] = [
        .auto: "grid.auto",
        .twoByTwo: "2×2",
        .threeByThree: "3×3",
        .fourByFour: "4×4",
        .threeBySeven: "3×7",
    ]

    var gridSize: GridSize {
        switch self {
        case .auto: return .auto
        case .twoByTwo: return .twoByTwo
        case .threeByThree: return .threeByThree
        case .fourByFour: return .fourByFour
        case .threeBySeven: return .threeBySeven
        }
    }
}

struct SelectFolderIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "widget.folder"
    static var description = IntentDescription("widget.description")

    @Parameter(title: "widget.folder")
    var folder: FolderEntity?

    @Parameter(title: "widget.gridSize", default: .auto)
    var gridSize: GridSizeOption

    /// Lưới tùy chỉnh: đặt > 0 để ghi đè cỡ lưới ở trên.
    @Parameter(title: "widget.customColumns", default: 0)
    var customColumns: Int

    @Parameter(title: "widget.customRows", default: 0)
    var customRows: Int
}

/// Mở thẳng app đích bằng universal link, không qua app chính.
struct OpenAppIntent: AppIntent {
    static var title: LocalizedStringResource = "widget.openApp"
    @Parameter(title: "URL") var urlString: String
    init() { urlString = "" }
    init(url: URL) { urlString = url.absoluteString }
    func perform() async throws -> some IntentResult {
        if let url = URL(string: urlString) {
            return .result(opensIntent: OpenURLIntent(url))
        }
        return .result()
    }
}

// MARK: - Timeline (tĩnh, chỉ nạp lại khi dữ liệu đổi)

struct FolderEntry: TimelineEntry {
    let date: Date
    let folder: Folder
    let gridSize: GridSize
    var customColumns: Int = 0
    var customRows: Int = 0
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> FolderEntry {
        FolderEntry(date: .now, folder: .sample, gridSize: .auto)
    }

    func snapshot(for configuration: SelectFolderIntent, in context: Context) async -> FolderEntry {
        await entryWithIcons(for: configuration)
    }

    func timeline(for configuration: SelectFolderIntent, in context: Context) async -> Timeline<FolderEntry> {
        // App chính gọi reloadAllTimelines() sau mỗi lần lưu;
        // hẹn làm mới sau 1 giờ làm lưới an toàn nếu lỡ mất reload.
        Timeline(entries: [await entryWithIcons(for: configuration)],
                 policy: .after(Date().addingTimeInterval(3600)))
    }

    /// Widget tự tải icon thật nếu App Group không đồng bộ được
    /// với app chính (ký sideload hay mất App Group).
    private func entryWithIcons(for configuration: SelectFolderIntent) async -> FolderEntry {
        var result = entry(for: configuration)
        var folder = result.folder
        var changed = false
        for i in folder.apps.indices
        where folder.apps[i].iconFileName == nil && !folder.apps[i].isSpacer {
            if let fileName = await IconStore.fetchIcon(for: folder.apps[i]) {
                folder.apps[i].iconFileName = fileName
                changed = true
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

    private func entry(for configuration: SelectFolderIntent) -> FolderEntry {
        let folders = FolderStore.load()
        let folder = folders.first { $0.id == configuration.folder?.id }
            ?? folders.first
            ?? .sample
        // Widget để Auto thì theo cỡ lưới mặc định trong Cài đặt
        var grid = configuration.gridSize.gridSize
        if grid == .auto {
            grid = FolderStore.loadSettings().defaultGridSize
        }
        return FolderEntry(date: .now, folder: folder, gridSize: grid,
                           customColumns: configuration.customColumns,
                           customRows: configuration.customRows)
    }
}

// MARK: - Giao diện

struct FolderWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: FolderEntry

    var body: some View {
        GeometryReader { geo in
            let isAccessory = family == .accessoryRectangular || family == .accessoryCircular
            let columns = entry.customColumns > 0 && !isAccessory
                ? min(max(entry.customColumns, 1), 6)
                : entry.gridSize.columns(for: family)
            let rows = entry.customRows > 0 && !isAccessory
                ? min(max(entry.customRows, 1), 7)
                : entry.gridSize.rows(for: family)
            let spacing: CGFloat = isAccessory ? 3 : 6
            let inset: CGFloat = isAccessory ? 4 : 20 // lề hai phía, vì đã tắt content margins
            let cell = min(
                (geo.size.width - inset - spacing * CGFloat(columns - 1)) / CGFloat(columns),
                (geo.size.height - inset - spacing * CGFloat(rows - 1)) / CGFloat(rows)
            )
            let apps = Array(entry.folder.apps.prefix(columns * rows))

            VStack {
                Spacer(minLength: 0)
                if apps.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: spacing) {
                        ForEach(0..<rows, id: \.self) { row in
                            HStack(spacing: spacing) {
                                ForEach(0..<columns, id: \.self) { column in
                                    let index = row * columns + column
                                    if index < apps.count, !apps[index].isSpacer {
                                        cellView(apps[index], size: cell)
                                    } else if index < apps.count {
                                        Color.clear.frame(width: cell, height: cell)
                                    } else {
                                        Link(destination: URL(string: "eldfolder://open")!) {
                                            RoundedRectangle(
                                                cornerRadius: entry.folder.style.cornerStyle
                                                    .radius(for: cell))
                                                .fill(.white.opacity(
                                                    contrast == .increased ? 0.25 : 0.08))
                                                .frame(width: cell, height: cell)
                                        }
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
                if entry.folder.style.backgroundStyle == .transparent
                    && family != .accessoryRectangular
                    && family != .accessoryCircular {
                    // Liquid Glass trong suốt: đồng bộ hình nền phía sau
                    Color.clear
                        .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 24))
                }
            }
        }
        .containerBackground(for: .widget) {
            let style = entry.folder.style
            if family == .accessoryRectangular || family == .accessoryCircular {
                Color.clear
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
    private func cellView(_ app: AppItem, size: CGFloat) -> some View {
        let showName = entry.folder.style.showNames
            && family != .accessoryRectangular && family != .accessoryCircular
        let iconSize = size * entry.folder.style.iconScale * (showName ? 0.78 : 1)
        let icon = VStack(spacing: 1) {
            AppIconView(app: app, size: iconSize,
                        cornerStyle: entry.folder.style.cornerStyle)
            if showName {
                Text(app.name)
                    .font(.system(size: max(7, size * 0.16)))
                    .lineLimit(1)
                    .foregroundStyle(.primary)
            }
        }
        .frame(width: size, height: size)
            .saturation(renderingMode == .accented ? 0 : 1)
            .accessibilityLabel(app.name)
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(
                        cornerRadius: entry.folder.style.cornerStyle.radius(for: size))
                        .stroke(.primary, lineWidth: 1.5)
                }
            }
        if let target = app.url, target.scheme == "https" {
            // Universal link: mở thẳng app đích, không qua EldFolder
            Button(intent: OpenAppIntent(url: target)) { icon }
                .buttonStyle(.plain)
        } else if let url = app.launchURL {
            Link(destination: url) { icon }
        } else {
            icon
        }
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
        .configurationDisplayName("widget.name")
        .description("widget.description")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryRectangular, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

@main
struct EldFolderWidgetBundle: WidgetBundle {
    var body: some Widget {
        EldFolderWidget()
    }
}
