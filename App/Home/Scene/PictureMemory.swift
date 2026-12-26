import UIKit

/// The scene Home's decoded pictures, up to 134 MB of them (the coast's, `HomeCoast`, and his drawings, `DrawnHome`), are let go when
/// nobody looks at them: in the background, where an app that holds little is kept longer, and when the system wants memory back. What
/// was asked for last stays, so the picture the app comes back with has nothing to wait for.
enum PictureMemory {
    /// Has `letGo` run at both, from now on. The pictures live as long as the app does, and so does this.
    static func lettingGo(_ letGo: @escaping @Sendable () -> Void) {
        Task { @MainActor in
            for moment in [UIApplication.didEnterBackgroundNotification, UIApplication.didReceiveMemoryWarningNotification] {
                _ = NotificationCenter.default.addObserver(forName: moment, object: nil, queue: nil) { _ in letGo() }
            }
        }
    }
}
