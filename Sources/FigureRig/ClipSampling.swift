import Foundation

/// How a key track eases from a key to the next (FORMAT.md, "Keys and easing"): the outgoing key's ease.
enum ClipEase: Sendable, Equatable {
    /// A cubic Hermite with the keys' tangents (`ClipKeys.tangents`), the default.
    case smooth
    case linear
    /// The value stays until the next key.
    case hold
    /// A cubic Bézier in the CSS convention (x1, y1, x2, y2); the named eases are these.
    case bezier(Double, Double, Double, Double)
}

/// A key of a numeric track.
struct ClipKey: Sendable, Equatable {
    let time: Double
    let value: Double
    let ease: ClipEase
}

/// A numeric channel's keys (times strictly increasing) and each key's tangent for `smooth` segments.
struct ClipKeys: Sendable, Equatable {
    let keys: [ClipKey]
    /// Value per second at each key (the lab's `keyTangent`).
    let tangents: [Double]

    init(_ keys: [ClipKey]) {
        self.keys = keys
        tangents = keys.indices.map { Self.tangent(keys, $0) }
    }

    /// Zero at the first and the last key and at turning points; otherwise the slope between the neighbours, limited to
    /// three times the smaller adjacent slope, so a segment never overshoots its keys (a monotone cubic).
    private static func tangent(_ keys: [ClipKey], _ j: Int) -> Double {
        guard j > 0, j < keys.count - 1 else { return 0 }
        let a = keys[j - 1], k = keys[j], b = keys[j + 1]
        let dl = (k.value - a.value) / (k.time - a.time), dr = (b.value - k.value) / (b.time - k.time)
        if dl * dr <= 0 { return 0 }
        let m = (b.value - a.value) / (b.time - a.time), limit = 3 * min(abs(dl), abs(dr))
        return abs(m) > limit ? (m < 0 ? -limit : limit) : m
    }

    /// The channel at time `t` (the lab's `sampleKeys`): the first key's value before it, the last key's after it.
    func sample(_ t: Double) -> Double {
        let n = keys.count
        if t <= keys[0].time { return keys[0].value }
        if t >= keys[n - 1].time { return keys[n - 1].value }
        var lo = 0, hi = n - 1
        while hi - lo > 1 {
            let mid = (lo + hi) >> 1
            if keys[mid].time <= t { lo = mid } else { hi = mid }
        }
        let a = keys[lo], b = keys[lo + 1], h = b.time - a.time, u = (t - a.time) / h
        switch a.ease {
        case .hold:
            return a.value
        case .linear:
            return a.value + (b.value - a.value) * u
        case .smooth:
            let m0 = tangents[lo] * h, m1 = tangents[lo + 1] * h, u2 = u * u, u3 = u2 * u
            return (2 * u3 - 3 * u2 + 1) * a.value + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * b.value + (u3 - u2) * m1
        case let .bezier(x1, y1, x2, y2):
            return a.value + (b.value - a.value) * Self.bezier(x1, y1, x2, y2, u)
        }
    }

    /// Cubic Bézier easing (CSS): solves x(s) = u by up to 8 Newton steps (then 50 bisection steps if Newton strayed) and
    /// returns y(s).
    static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ u: Double) -> Double {
        let ax = 1 + 3 * x1 - 3 * x2, bx = 3 * x2 - 6 * x1, cx = 3 * x1
        let ay = 1 + 3 * y1 - 3 * y2, by = 3 * y2 - 6 * y1, cy = 3 * y1
        func x(_ s: Double) -> Double { ((ax * s + bx) * s + cx) * s }
        func dx(_ s: Double) -> Double { (3 * ax * s + 2 * bx) * s + cx }
        var s = u
        for _ in 0..<8 {
            let d = dx(s)
            if abs(d) < 1e-6 { break }
            s = min(1, max(0, s - (x(s) - u) / d))
        }
        if abs(x(s) - u) > 1e-7 {
            var lo = 0.0, hi = 1.0
            s = u
            for _ in 0..<50 {
                if x(s) < u { lo = s } else { hi = s }
                s = (lo + hi) / 2
            }
        }
        return ((ay * s + by) * s + cy) * s
    }

    /// When the activation that contains `t` began (the lab's `activationStart`, for a weight track): the start of the run of
    /// positive weight around `t`, 0 if it runs from the clip's start; nil where the weight is 0.
    func activationStart(_ t: Double) -> Double? {
        if sample(t) <= 0 { return nil }
        var start = 0.0
        for i in keys.indices where keys[i].time <= t {
            if keys[i].value <= 0 {
                start = keys[i].ease == .hold && i + 1 < keys.count ? keys[i + 1].time : keys[i].time
            }
        }
        return min(start, t)
    }
}

extension Array where Element == ClipStepKey {
    /// A step track at time `t`: the value of the last key at or before `t`; nil before the first.
    func sample(_ t: Double) -> String? {
        var value: String?
        for key in self {
            if key.time <= t { value = key.value } else { break }
        }
        return value
    }
}

/// A clip sampled at a time of its own (the lab's `sampleClip`).
struct ClipSample {
    /// Keyed channels of the bones the mask owns (raw values: root.x is relative to the clip's anchor).
    var channels: [(ClipChannel, Double)] = []
    /// Per effector: its sampled target (nil without one).
    var targets = [SampledTarget?](repeating: nil, count: ClipEffector.allCases.count)
    var swaps: [(FigurePart, String?)] = []
    var order: String?

    struct SampledTarget {
        let space: ClipSpace
        /// The weight channel, held in 0…1.
        let weight: Double
        /// The keyed channels; nil for a channel to capture.
        let x: Double?
        let y: Double?
        let roll: Double?
    }

    init(_ clip: FigureClip, at t: Double) {
        for channel in ClipChannel.allCases where clip.mask[channel.bone.rawValue] > 0 {
            if let keys = clip.channels[channel.rawValue] { channels.append((channel, keys.sample(t))) }
        }
        for effector in ClipEffector.allCases {
            guard let target = clip.targets[effector.rawValue] else { continue }
            targets[effector.rawValue] = SampledTarget(
                space: target.space, weight: min(1, max(0, target.weight.sample(t))),
                x: target.x?.sample(t), y: target.y?.sample(t), roll: target.roll?.sample(t)
            )
        }
        for part in FigurePart.allCases {
            if let keys = clip.swaps[part] { swaps.append((part, keys.sample(t))) }
        }
        order = clip.order.isEmpty ? nil : clip.order.sample(t)
    }
}
