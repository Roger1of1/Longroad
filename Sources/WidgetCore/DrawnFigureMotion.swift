import Foundation

/// Whether he moves in the Home Screen widget, or stands still in one picture of what he would do (18 November 2026; one rule for every
/// still since 25 December). Free of SwiftUI, so that it is tested anywhere; the widget's view reads the environment.
public enum DrawnFigureMotion {

    /// What the widget's environment says (`widgetFamily`, `widgetRenderingMode`, `isLuminanceReduced`, `accessibilityReduceMotion`,
    /// `showsWidgetContainerBackground`, Low Power Mode from `ProcessInfo`, and the kill switch from the App Group).
    public struct Environment: Sendable, Equatable {
        /// `widgetRenderingMode`: full colour; accented (the tinted and clear Home Screens: two inks, he in the accent); vibrant (the Lock
        /// Screen, StandBy at night: one ink by luminance).
        public enum Rendering: Sendable, Equatable { case fullColor, accented, vibrant }

        public var rendering: Rendering
        /// `isLuminanceReduced`: Always-On, where the system performs no animation.
        public var luminanceReduced: Bool
        public var reduceMotion: Bool
        /// `showsWidgetContainerBackground`: false in StandBy. Not a reason to stand still (Roger, 20 November 2026), said on the tester's
        /// line.
        public var showsContainerBackground: Bool
        /// Low Power Mode when the entry was drawn: not a reason either (the same day), said there because the system may slow its timers.
        public var lowPower: Bool
        /// Settings' "Moving widget" is off, or the build's widget never moves: read before anything else, so that a widget that misbehaves
        /// on one phone can be stopped without a new build (the outside review's W-4).
        public var switchedOff: Bool

        public init(
            rendering: Rendering = .fullColor, luminanceReduced: Bool = false, reduceMotion: Bool = false,
            showsContainerBackground: Bool = true, lowPower: Bool = false, switchedOff: Bool = false
        ) {
            self.rendering = rendering
            self.luminanceReduced = luminanceReduced
            self.reduceMotion = reduceMotion
            self.showsContainerBackground = showsContainerBackground
            self.lowPower = lowPower
            self.switchedOff = switchedOff
        }

        /// Why he stands still here; nil: he moves.
        public var still: Still? {
            if switchedOff { return .switchedOff }
            if reduceMotion { return .reduceMotion }
            if luminanceReduced { return .luminanceReduced }
            return nil
        }
    }

    /// Why he stands still.
    public enum Still: Sendable, Equatable {
        /// "Moving widget" is off.
        case switchedOff
        case reduceMotion
        case luminanceReduced
        /// The first second of a timeline the widget has not drawn moving lately (`DrawnFigureTimeline.warmUp`): one picture, no timers,
        /// while the system prepares the entry that moves.
        case startingUp
        /// This many of the fonts asked about are not registered (the widget's `UIAppFonts`): a timer would show its digits.
        case fontsMissing(Int)

        /// For the diagnostics report (`DrawnFigureReceipt.still`).
        public var inWords: String {
            switch self {
            case .switchedOff: "switched off"
            // (Which one would say something of the person.)
            case .reduceMotion, .luminanceReduced: "a setting of the phone"
            case .startingUp: "starting up"
            case .fontsMissing(let count): "\(count) fonts missing"
            }
        }
    }
}
