import SwiftUI

@main
struct LongroadRunnerApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--font-check") {
                FontCheckView()
            } else {
                RunnerHomeView()
            }
            #else
            RunnerHomeView()
            #endif
        }
    }
}
