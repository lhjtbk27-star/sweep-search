import SwiftUI

/// 改名只改这里 + project.yml 里的 CFBundleDisplayName。
enum AppConfig {
    static let displayName = "一扫即搜"
}

@main
struct SweepSearchApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
