#if DEBUG
import Observation
import SwiftUI

/// How often this run has asked the system for something, in a UI test (25 December 2026, D-UI-25): "Look around first" asks for nothing,
/// "Use my data" for Health access once. The stubs that stand in for the system count here (`StubHealthAuthorizer`,
/// `RecordingNotificationScheduler`), and `UITestRequestMark` tells a test.
@Observable @MainActor
final class UITestRequests {
    static let shared = UITestRequests()

    private(set) var health = 0
    private(set) var notifications = 0

    func askedForHealth() {
        health += 1
    }

    func askedForNotifications() {
        notifications += 1
    }
}

/// The two counts as the value of an invisible element, "health 1, notifications 0" (`-DVRequestMark YES`). Nothing to see and nothing to
/// touch; not for VoiceOver, so no audit or screenshot asks for it.
struct UITestRequestMark: View {
    private let requests = UITestRequests.shared

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: "requests"))
            .accessibilityValue(Text(verbatim: "health \(requests.health), notifications \(requests.notifications)"))
            .accessibilityIdentifier(AccessibilityID.Root.requests)
            .allowsHitTesting(false)
    }
}
#endif
