import SwiftUI
import UIKit

@main
struct EldFolderApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    handle(url)
                }
        }
    }

    /// Widget không mở thẳng app khác được: Link trong widget luôn
    /// kích hoạt app chứa widget và chuyển URL cho nó. Nên ô widget
    /// link tới `eldfolder://launch?target=<scheme đích>`, app chính
    /// nhận rồi mở scheme đích ngay lập tức.
    private func handle(_ url: URL) {
        guard url.scheme == "eldfolder", url.host == "launch",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let target = components.queryItems?
                .first(where: { $0.name == "target" })?.value,
              let targetURL = URL(string: target),
              targetURL.scheme != "eldfolder" else { return }
        // Chờ một nhịp ngắn để scene kịp active khi mở từ trạng thái lạnh
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            UIApplication.shared.open(targetURL)
        }
    }
}
