import AppIntents
import SwiftUI
import WidgetKit

struct GridConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Chọn ứng dụng" }
    static var description: IntentDescription { "Chọn ứng dụng theo từng ô, từ trái sang phải." }
    @Parameter(title: "Ô 1") var app1: SystemShortcut?
    @Parameter(title: "Ô 2") var app2: SystemShortcut?
    @Parameter(title: "Ô 3") var app3: SystemShortcut?
    @Parameter(title: "Ô 4") var app4: SystemShortcut?
    @Parameter(title: "Ô 5") var app5: SystemShortcut?
    @Parameter(title: "Ô 6") var app6: SystemShortcut?
    @Parameter(title: "Ô 7") var app7: SystemShortcut?
    @Parameter(title: "Ô 8") var app8: SystemShortcut?
    @Parameter(title: "Ô 9") var app9: SystemShortcut?
    var slots: [SystemShortcut?] {
        [app1, app2, app3, app4, app5, app6, app7, app8, app9]
    }
}

struct GridEntry: TimelineEntry {
    let date: Date
    let slots: [SystemShortcut?]
}

struct GridProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> GridEntry {
        GridEntry(date: .now, slots: Array(repeating: nil, count: 9))
    }

    func snapshot(for configuration: GridConfiguration, in context: Context) async -> GridEntry {
        GridEntry(date: .now, slots: configuration.slots)
    }

    func timeline(for configuration: GridConfiguration, in context: Context) async -> Timeline<GridEntry> {
        Timeline(entries: [GridEntry(date: .now, slots: configuration.slots)], policy: .never)
    }
}

struct GridView: View {
    let entry: GridEntry
    private let inks: [Color] = [.indigo, .teal, .orange, .purple, .blue, .pink, .green, .cyan, .indigo]

    var body: some View {
        VStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { col in
                        tile(row * 3 + col)
                    }
                }
            }
        }
        .padding(9)
        .containerBackground(for: .widget) {
            LinearGradient(colors: [Color(white: 0.17), Color(white: 0.06)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    @ViewBuilder
    private func tile(_ index: Int) -> some View {
        if let action = entry.slots[index] {
            Button(intent: RunSystemShortcutIntent(shortcut: action)) {
                Text(action.displayRepresentation.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .lineLimit(2).minimumScaleFactor(0.64)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .padding(2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(inks[index].gradient, in: RoundedRectangle(cornerRadius: 11))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            Text(String(index + 1))
                .font(.caption.bold()).foregroundStyle(.white.opacity(0.65))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 11))
        }
    }
}

@main
struct DirectGrid: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "FolderX.DirectGrid", intent: GridConfiguration.self,
                               provider: GridProvider()) { entry in
            GridView(entry: entry)
        }
        .configurationDisplayName("FolderX Direct")
        .description("Nhấn giữ và chọn Sửa tiện ích để gán ứng dụng cho 9 ô.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
