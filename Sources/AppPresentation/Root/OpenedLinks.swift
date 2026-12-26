import AppCore
import Foundation
import Observation

/// The link the app was opened with, kept until a screen that can follow it stands (25 December 2026). SwiftUI hands a link to the views that
/// are there when it arrives, and when the link starts the app only the root is: Home and the first run come once the composition root is
/// built. So the root hears every link (`AppRootView`), and the screen that stands takes it from here, once.
///
/// What is kept is what the link means, never its URL: WHOOP's callback would carry an authorization code.
@Observable @MainActor
public final class OpenedLinks {

    /// The link nobody has followed yet; a newer one takes its place.
    public private(set) var waiting: AppLink?

    public init() {}

    /// A link has arrived. One that leads to no screen of the app is not kept; the root logs it.
    @discardableResult
    public func opened(_ url: URL) -> AppLink {
        let link: AppLink = AppLink.parse(url)
        switch link {
        case .scene, .answer: waiting = link
        case .whoopCallback, .unknown: break
        }
        return link
    }

    /// The waiting link, for the screen that follows it; nil the second time.
    public func take() -> AppLink? {
        guard let link = waiting else { return nil }
        waiting = nil
        return link
    }
}
