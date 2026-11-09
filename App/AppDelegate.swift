import UIKit

/// The app delegate (`LongroadApp`'s `@UIApplicationDelegateAdaptor`, D1, 8 November 2026). It does one thing: executes the
/// HealthKit observer queries when the process launches, before anything awaits (`HealthObserverAdapter.executeAtLaunch`).
/// HealthKit relaunches the app in the background for a delivery and answers only queries executed in that process; a background
/// launch connects no UI scene, so the root view's `.task` cannot be the place. The rest of the launch stays where it was: the
/// BGTask handler, the notification delegate and MetricKit in `LongroadApp.init`, the composition root on first use.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        HealthObserverAdapter.executeAtLaunch()
        return true
    }
}
