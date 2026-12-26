import SwiftUI

@main
struct EldFolderApp: App {
    @Environment(\.scenePhase) private var phase
    @AppStorage("foregroundCount") private var count = 0
    var body: some Scene {
        WindowGroup { ContentView().tint(.blue) }
            .onChange(of: phase, initial: true) { _, state in
                if state == .active { count += 1 }
            }
    }
}

struct MiniGrid: View {
    let folder: Folder
    var side: CGFloat
    var body: some View {
        let size = (side - 24) / 3
        VStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { col in
                        let i = row * 3 + col
                        if folder.apps.indices.contains(i), !folder.apps[i].isSpacer {
                            AppIconView(app: folder.apps[i], size: size, cornerStyle: folder.style.cornerStyle,style:folder.style)
                        } else {
                            RoundedRectangle(cornerRadius: size * 0.25).fill(.secondary.opacity(0.14))
                                .frame(width: size, height: size)
                        }
                    }
                }
            }
        }
        .padding(8)
        .background { Panel(style: folder.style).clipShape(RoundedRectangle(cornerRadius: side * 0.21)) }
    }
}

struct ExpandedFolder: View {
    let folder: Folder
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var ready = false
    @State private var failed = false
    var body: some View {
        ZStack {
            folder.style.gradient.opacity(0.7).ignoresSafeArea()
            VStack(spacing: 20) {
                HStack {
                    Text(folder.name).font(.title.bold()).lineLimit(1)
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark") }.buttonStyle(.glass)
                }
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 20) {
                        ForEach(Array(folder.apps.enumerated()), id: \.element.id) { i, app in
                            if app.isSpacer { Color.clear } else {
                                Button {
                                    if let id = app.bundleID, useBundle(id,method:app.openingMethod) {
                                        failed = FXRequestLaunch(id) != 1
                                        return
                                    }
                                    let url = app.hasValidScheme ? URL(string: AppItem.normalizedScheme(app.urlScheme)) : app.url
                                    guard let url else { failed = true; return }
                                    UIApplication.shared.open(url) { ok in failed = !ok }
                                } label: {
                                    VStack {
                                        AppIconView(app: app, size: 54, cornerStyle: folder.style.cornerStyle,style:folder.style)
                                        Text(app.name).font(.caption).lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                                .scaleEffect(ready || reduced ? 1 : 0.72)
                                .opacity(ready ? 1 : 0)
                                .animation(reduced ? nil : .spring(duration: 0.34, bounce: 0.18).delay(Double(min(i,12))*0.018), value: ready)
                            }
                        }
                    }.padding(.vertical)
                }
            }
            .padding(22).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 36)).padding(14)
        }
        .onAppear { ready = true }
        .alert("Không mở được ứng dụng", isPresented: $failed) { Button("OK") {} }
    }
}
