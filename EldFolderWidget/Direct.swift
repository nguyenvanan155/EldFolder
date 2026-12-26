import AppIntents
import SwiftUI
import WidgetKit

struct GridConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Chọn ứng dụng" }
    static var description: IntentDescription { "Chọn ứng dụng theo từng ô, từ trái sang phải." }
    @Parameter(title: "Mã icon từ FolderX (tùy chọn)") var code: String?
    @Parameter(title: "1 • Open App…") var app1: SystemShortcut?
    @Parameter(title: "2 • Open App…") var app2: SystemShortcut?
    @Parameter(title: "3 • Open App…") var app3: SystemShortcut?
    @Parameter(title: "4 • Open App…") var app4: SystemShortcut?
    @Parameter(title: "5 • Open App…") var app5: SystemShortcut?
    @Parameter(title: "6 • Open App…") var app6: SystemShortcut?
    @Parameter(title: "7 • Open App…") var app7: SystemShortcut?
    @Parameter(title: "8 • Open App…") var app8: SystemShortcut?
    @Parameter(title: "9 • Open App…") var app9: SystemShortcut?
    @Parameter(title: "10 • Open App…") var app10: SystemShortcut?
    @Parameter(title: "11 • Open App…") var app11: SystemShortcut?
    @Parameter(title: "12 • Open App…") var app12: SystemShortcut?
    @Parameter(title: "13 • Open App…") var app13: SystemShortcut?
    @Parameter(title: "14 • Open App…") var app14: SystemShortcut?
    @Parameter(title: "15 • Open App…") var app15: SystemShortcut?
    @Parameter(title: "16 • Open App…") var app16: SystemShortcut?
    @Parameter(title: "17 • Open App…") var app17: SystemShortcut?
    @Parameter(title: "18 • Open App…") var app18: SystemShortcut?
    @Parameter(title: "19 • Open App…") var app19: SystemShortcut?
    @Parameter(title: "20 • Open App…") var app20: SystemShortcut?
    @Parameter(title: "21 • Open App…") var app21: SystemShortcut?
    @Parameter(title: "22 • Open App…") var app22: SystemShortcut?
    @Parameter(title: "23 • Open App…") var app23: SystemShortcut?
    @Parameter(title: "24 • Open App…") var app24: SystemShortcut?
    @Parameter(title: "25 • Open App…") var app25: SystemShortcut?
    @Parameter(title: "26 • Open App…") var app26: SystemShortcut?
    @Parameter(title: "27 • Open App…") var app27: SystemShortcut?
    @Parameter(title: "28 • Open App…") var app28: SystemShortcut?
    @Parameter(title: "29 • Open App…") var app29: SystemShortcut?
    @Parameter(title: "30 • Open App…") var app30: SystemShortcut?
    @Parameter(title: "31 • Open App…") var app31: SystemShortcut?
    @Parameter(title: "32 • Open App…") var app32: SystemShortcut?
    @Parameter(title: "33 • Open App…") var app33: SystemShortcut?
    @Parameter(title: "34 • Open App…") var app34: SystemShortcut?
    @Parameter(title: "35 • Open App…") var app35: SystemShortcut?
    @Parameter(title: "36 • Open App…") var app36: SystemShortcut?

    var slots: [SystemShortcut?] {
        [app1, app2, app3, app4, app5, app6, app7, app8, app9, app10, app11, app12, app13, app14, app15, app16, app17, app18, app19, app20, app21, app22, app23, app24, app25, app26, app27, app28, app29, app30, app31, app32, app33, app34, app35, app36]
    }
}

struct GridProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> FolderEntry {
        FolderEntry(date: .now, folder: .sample, gridSize: .auto)
    }
    func snapshot(for configuration: GridConfiguration, in context: Context) async -> FolderEntry {
        let code = configuration.code?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let saved = FolderCode.decode(code)
        if saved == nil && !code.isEmpty {
            return FolderEntry(date: .now, folder: Folder(name: ""), gridSize: .auto, invalid: true)
        }
        var folder = Folder(name: "Direct", style: saved?.style ?? FolderStyle())
        for (i, slot) in configuration.slots.enumerated() {
            var item = AppItem(name: "", urlScheme: "")
            item.isSpacer = true
            if let slot {
                let title = String(localized: slot.displayRepresentation.title)
                let cleaned = title.replacingOccurrences(of: "^(Open |Mở )", with: "", options: [.regularExpression,.caseInsensitive])
                if let app = AppCatalog.all.first(where: { $0.name.caseInsensitiveCompare(cleaned) == .orderedSame }) {
                    item = app.makeAppItem()
                } else if let saved, saved.apps.indices.contains(i) {
                    item = saved.apps[i]
                    item.isSpacer = false
                } else {
                    item = AppItem(name: title, urlScheme: "", symbol: "arrow.up.forward.app.fill")
                }
            }
            if !item.isSpacer && !IconStore.hasBundled(item) {
                item.id = "direct-" + String(i) + "-" + String(item.trackID ?? 0) + "-" + (item.bundleID ?? "custom")
                if item.bundleID != nil || item.artworkURL != nil || item.trackID != nil {
                    item.iconFileName = await IconStore.fetchIcon(for: item)
                }
            }
            folder.apps.append(item)
        }
        return FolderEntry(date: .now, folder: folder, gridSize: .auto, actions: configuration.slots)
    }
    func timeline(for configuration: GridConfiguration, in context: Context) async -> Timeline<FolderEntry> {
        Timeline(entries: [await snapshot(for: configuration, in: context)], policy: .never)
    }
}
struct DirectGrid: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "FolderX.DirectGrid", intent: GridConfiguration.self,
                               provider: GridProvider()) { entry in
            if entry.actions.isEmpty || entry.actions.contains(where: { $0 != nil }) {
                FolderWidgetView(entry: entry)
            } else {
                Text("Sửa tiện ích → Open App… → chọn app").font(.caption).padding().containerBackground(.fill.tertiary, for: .widget)
            }
        }
        .configurationDisplayName("FolderX Direct")
        .description("Chọn Open App… ở Get Started. Nhỏ 9, vừa 18, lớn 36 ô.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
