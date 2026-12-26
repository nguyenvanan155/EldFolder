import SwiftUI
import WidgetKit
import AppIntents

// Never send a custom scheme to OpenURLIntent. No FolderX URL, custom
// shortcut or foreground relay is involved in these legacy paths.
struct OneTapButton<Label: View>: View {
    let route: LaunchRoute
    @ViewBuilder var label: () -> Label
    var body: some View {
        if route.method == .intent, route.url.scheme?.lowercased() == "https" {
            Button(intent: OpenURLIntent(route.url)) { label().contentShape(Rectangle()) }
                .buttonStyle(.plain)
        } else {
            Link(destination:route.url) { label().contentShape(Rectangle()) }
        }
    }
}


struct BundleTile<Content: View>: View {
    let identifier: String
    let host: Bool
    @ViewBuilder var content: () -> Content
    var body: some View {
        if host {
            Button(intent:BackgroundBundleLaunch(identifier)) { content().contentShape(Rectangle()) }
                .buttonStyle(.plain)
        } else {
            Button(intent:WidgetBundleLaunch(identifier)) { content().contentShape(Rectangle()) }
                .buttonStyle(.plain)
        }
    }
}

private struct BundleEntry: TimelineEntry {
    let date = Date()
    let status = UserDefaults.standard.string(forKey:LaunchCheck.key) ?? "D · Chưa thử"
    let apps = ["fb","instagram","fb-messenger"].compactMap { name in
        AppCatalog.all.first { $0.schemeName == name }?.makeAppItem()
    }
}
private struct BundleProvider: TimelineProvider {
    func placeholder(in context: Context) -> BundleEntry { BundleEntry() }
    func getSnapshot(in context: Context, completion: @escaping (BundleEntry) -> Void) { completion(BundleEntry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<BundleEntry>) -> Void) {
        completion(Timeline(entries:[BundleEntry()],policy:.never))
    }
}

struct BundleTestWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"FolderX.BundleTest",provider:BundleProvider()) { entry in
            VStack(spacing:4) {
                ForEach([false,true],id:\.self) { host in
                    HStack(spacing:4) {
                        Text(host ? "E" : "D").font(.headline).frame(width:16)
                        ForEach(entry.apps) { app in
                            if let id = app.bundleID {
                                BundleTile(identifier:id,host:host) {
                                    AppIconView(app:app,size:36)
                                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                                        .accessibilityLabel(app.name)
                                }
                            }
                        }
                    }
                }
                Text(entry.status).lineLimit(1).minimumScaleFactor(0.65).font(.caption2.monospacedDigit())
                Text("E → Cài đặt FolderX").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(8)
            .containerBackground(.fill.tertiary,for:.widget)
        }
        .configurationDisplayName("FolderX • Bundle ID")
        .description("Hàng D chạy từ widget. Hàng E chạy nền. Không cần cài phím tắt.")
        .supportedFamilies([.systemSmall,.systemMedium])
        .contentMarginsDisabled()
    }
}
