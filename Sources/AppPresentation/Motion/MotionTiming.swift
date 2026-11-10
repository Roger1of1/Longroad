import Foundation

/// A timing curve of the notebook's motion: a cubic Bézier through (0, 0), (`x1`, `y1`), (`x2`, `y2`), (1, 1) over `duration`
/// seconds, the form SwiftUI's `Animation.timingCurve` and CSS's `cubic-bezier()` both take, so the app and the timing demo
/// (docs/specs/ui-mocks/motion-v1) run the same numbers. Pure; the app builds the SwiftUI animation from it.
public struct MotionCurve: Sendable, Equatable {
    public let x1: Double
    public let y1: Double
    public let x2: Double
    public let y2: Double
    public let duration: TimeInterval

    public init(x1: Double, y1: Double, x2: Double, y2: Double, duration: TimeInterval) {
        self.x1 = x1
        self.y1 = y1
        self.x2 = x2
        self.y2 = y2
        self.duration = duration
    }

    /// The notebook's ease-out (the cubic ease-out, 0.22, 0.61, 0.36, 1): off the mark at once, slowing into the end, never past it.
    public static func easeOut(_ duration: TimeInterval) -> MotionCurve {
        MotionCurve(x1: 0.22, y1: 0.61, x2: 0.36, y2: 1, duration: duration)
    }

    /// A strong ease-out (0.16, 1, 0.3, 1): most of the way in the first third, then a long settle, as an instrument's needle.
    public static func strongEaseOut(_ duration: TimeInterval) -> MotionCurve {
        MotionCurve(x1: 0.16, y1: 1, x2: 0.3, y2: 1, duration: duration)
    }

    /// An even pace (marks made one after another).
    public static func linear(_ duration: TimeInterval) -> MotionCurve {
        MotionCurve(x1: 0, y1: 0, x2: 1, y2: 1, duration: duration)
    }

    /// The curve's value when `fraction` of its duration has passed (0 before the start, 1 after the end).
    public func value(at fraction: Double) -> Double {
        guard fraction.isFinite, fraction > 0 else { return 0 }
        guard fraction < 1 else { return 1 }
        // x(s) rises with s for control points in 0...1, so the parameter is found by halving.
        var lower: Double = 0
        var upper: Double = 1
        for _ in 0..<48 {
            let middle: Double = (lower + upper) / 2
            if Self.bezier(middle, x1, x2) < fraction {
                lower = middle
            } else {
                upper = middle
            }
        }
        return Self.bezier((lower + upper) / 2, y1, y2)
    }

    /// The curve's value `seconds` after its start.
    public func value(after seconds: TimeInterval) -> Double {
        guard duration > 0 else { return seconds >= 0 ? 1 : 0 }
        return value(at: seconds / duration)
    }

    /// One coordinate of the Bézier at parameter `s`: the end points are 0 and 1, `a` and `b` the two control values.
    private static func bezier(_ s: Double, _ a: Double, _ b: Double) -> Double {
        let r: Double = 1 - s
        return 3 * r * r * s * a + 3 * r * s * s * b + s * s * s
    }
}

/// A spring of the notebook's motion, by its response (the period of the undamped oscillation, seconds) and its damping
/// fraction, the parameters of SwiftUI's `Animation.spring(response:dampingFraction:)`. The notebook's springs are critically
/// damped (1): paper laid down does not bounce. Pure; the app builds the SwiftUI animation from it.
public struct MotionSpring: Sendable, Equatable {
    public let response: Double
    /// 1 is critically damped; below 1 the spring overshoots. Values above 1 are read as 1.
    public let dampingFraction: Double

    public init(response: Double, dampingFraction: Double) {
        self.response = response
        self.dampingFraction = dampingFraction
    }

    /// How far the spring has come `seconds` after it was released from rest, from 0 towards 1.
    public func value(after seconds: TimeInterval) -> Double {
        guard seconds.isFinite, seconds > 0, response > 0 else { return seconds > 0 ? 1 : 0 }
        let omega: Double = 2 * Double.pi / response
        let damping: Double = min(max(dampingFraction, 0), 1)
        guard damping < 1 else {
            return 1 - (1 + omega * seconds) * exp(-omega * seconds)
        }
        let damped: Double = omega * (1 - damping * damping).squareRoot()
        let decay: Double = exp(-damping * omega * seconds)
        return 1 - decay * (cos(damped * seconds) + damping * omega / damped * sin(damped * seconds))
    }

    /// How far past its end the spring goes at most, as a share of the way (0 for a critically damped spring).
    public var overshoot: Double {
        let damping: Double = min(max(dampingFraction, 0), 1)
        guard damping < 1 else { return 0 }
        return exp(-damping * Double.pi / (1 - damping * damping).squareRoot())
    }

    /// The time after which the spring stays within `tolerance` of its end (a share of the way; 0.001 by default, under a
    /// tenth of a point for the notebook's travels).
    public func settlingTime(within tolerance: Double = 0.001) -> TimeInterval {
        guard response > 0, tolerance > 0 else { return 0 }
        let step: Double = response / 400
        var settled: TimeInterval = 0
        var time: TimeInterval = 0
        // Ten responses are far past any spring used here; the last moment outside the tolerance is the settling time.
        while time <= response * 10 {
            if abs(1 - value(after: time)) > tolerance { settled = time + step }
            time += step
        }
        return settled
    }
}

/// One beat of a motion sequence: it starts `delay` seconds after the sequence does and runs on `curve`.
public struct MotionBeat: Sendable, Equatable {
    public let delay: TimeInterval
    public let curve: MotionCurve

    public init(delay: TimeInterval, curve: MotionCurve) {
        self.delay = delay
        self.curve = curve
    }

    /// When the beat is over, in seconds from the sequence's start.
    public var end: TimeInterval { delay + curve.duration }
}
