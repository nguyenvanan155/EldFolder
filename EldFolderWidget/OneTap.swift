import SwiftUI
import WidgetKit
import AppIntents

// Never send a custom scheme to OpenURLIntent. No FolderX URL, custom
// shortcut or foreground relay is involved in the three test paths.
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

private struct TestEntry: TimelineEntry {
    let date = Date()
    let apps = ["fb","instagram","fb-messenger"].compactMap { name in
        AppCatalog.all.first { $0.schemeName == name }?.makeAppItem()
    }
}
private struct TestProvider: TimelineProvider {
    func placeholder(in context: Context) -> TestEntry { TestEntry() }
    func getSnapshot(in context: Context, completion: @escaping (TestEntry) -> Void) { completion(TestEntry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<TestEntry>) -> Void) {
        completion(Timeline(entries:[TestEntry()], policy:.never))
    }
}

struct ComparisonWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"FolderX.Compare",provider:TestProvider()) { entry in
            HStack(spacing:6) {
                ForEach([OpeningMethod.intent,.link,.scheme], id:\.rawValue) { method in
                    VStack(spacing:3) {
                        Text(String(method.title.prefix(1))).font(.caption.bold())
                        ForEach(entry.apps) { app in
                            if let route = LaunchRoute.resolve(app.targetString,method) {
                                OneTapButton(route:route) {
                                    AppIconView(app:app,size:34)
                                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                                        .accessibilityLabel(app.name + " " + method.title)
                                }
                            }
                        }
                    }
                }
            }
            .padding(8)
            .containerBackground(.fill.tertiary,for:.widget)
        }
        .configurationDisplayName("FolderX • Test A/B/C")
        .description("Ba cột, ba cách mở. Thử Facebook, Instagram hoặc Messenger. Không cần thiết lập.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}
