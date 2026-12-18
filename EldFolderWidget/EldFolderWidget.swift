import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Cấu hình widget (giữ lâu widget → Sửa widget)

struct FolderEntity: AppEntity {
    var id: String
    var name: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "widget.folder"
    static var defaultQuery = FolderQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct FolderQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [FolderEntity] {
        FolderStore.load()
            .filter { identifiers.contains($0.id) }
            .map { FolderEntity(id: $0.id, name: $0.name) }
    }

    func suggestedEntities() async throws -> [FolderEntity] {
        FolderStore.load().map { FolderEntity(id: $0.id, name: $0.name) }
    }

    func defaultResult() async -> FolderEntity? {
        FolderStore.load().first.map { FolderEntity(id: $0.id, name: $0.name) }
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
}

// MARK: - Timeline (tĩnh, chỉ nạp lại khi dữ liệu đổi)

struct FolderEntry: TimelineEntry {
    let date: Date
    let folder: Folder
    let gridSize: GridSize
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> FolderEntry {
        FolderEntry(date: .now, folder: .sample, gridSize: .auto)
    }

    func snapshot(for configuration: SelectFolderIntent, in context: Context) async -> FolderEntry {
        entry(for: configuration)
    }

    func timeline(for configuration: SelectFolderIntent, in context: Context) async -> Timeline<FolderEntry> {
        // App chính gọi reloadAllTimelines() sau mỗi lần lưu,
        // nên không cần lịch làm mới định kỳ.
        Timeline(entries: [entry(for: configuration)], policy: .never)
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
        return FolderEntry(date: .now, folder: folder, gridSize: grid)
    }
}

// MARK: - Giao diện

struct FolderWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityContrast) private var contrast
    let entry: FolderEntry

    var body: some View {
        GeometryReader { geo in
            let columns = entry.gridSize.columns(for: family)
            let rows = entry.gridSize.rows(for: family)
            let spacing: CGFloat = 6
            let inset: CGFloat = 20 // lề hai phía, vì đã tắt content margins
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
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.fixed(cell), spacing: spacing),
                                       count: columns),
                        spacing: spacing
                    ) {
                        ForEach(apps) { app in
                            cellView(app, size: cell)
                        }
                        ForEach(0..<max(0, columns * rows - apps.count), id: \.self) { _ in
                            RoundedRectangle(
                                cornerRadius: entry.folder.style.cornerStyle.radius(for: cell))
                                .fill(.white.opacity(contrast == .increased ? 0.25 : 0.08))
                                .frame(width: cell, height: cell)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .containerBackground(for: .widget) {
            if entry.folder.style.transparent {
                Color.clear
            } else {
                ZStack {
                    entry.folder.style.gradient
                    // Chế độ tối: phủ đen nhẹ; sáng: phủ trắng nhẹ
                    (colorScheme == .dark ? Color.black : Color.white)
                        .opacity(contrast == .increased ? 0 : 0.08)
                }
            }
        }
    }

    @ViewBuilder
    private func cellView(_ app: AppItem, size: CGFloat) -> some View {
        let icon = AppIconView(app: app, size: size,
                               cornerStyle: entry.folder.style.cornerStyle)
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(
                        cornerRadius: entry.folder.style.cornerStyle.radius(for: size))
                        .stroke(.primary, lineWidth: 1.5)
                }
            }
        if let url = app.url {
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
            .foregroundStyle(.white)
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
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

@main
struct EldFolderWidgetBundle: WidgetBundle {
    var body: some Widget {
        EldFolderWidget()
    }
}
