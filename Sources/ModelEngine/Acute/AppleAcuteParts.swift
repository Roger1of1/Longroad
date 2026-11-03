import Foundation
import VitalsCore

/// The parts of the Apple acute-gap candidates (preregistration `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`,
/// sections 4 and 5, approved by Roger on 3 November 2026; Stage A, lab only), carried by `AcuteTuning.apple`.
///
/// `EngineRunner` reads them only for a profile whose night source is Apple Watch (`UserProfile.nightSource == .appleWatch`); on a
/// WHOOP-format profile every part is ignored. `.production` turns every part off and reproduces ModelEngine 2.19.0 bit for bit
/// (no version moves, every fingerprint stays). Adopting any other value is an engine output change (section 5, Stage B).
///
/// - `route`: the plain sleeping-RHR rule (section 4.1, `AppleAcuteRoute`), in place of the confirmation's red (C1) or beside it (C2).
/// - `coGateDelta`: a confirmation is also red when the confirming row and the two before are route-elevated at this δ (C3).
/// - `gateCountsHotNightSkin`: the secondary gate counts skin temperature on R4 hot nights too (ModelEngine 2.2.0's gate; C4a).
/// - `gateMergesRespiratoryNights`: the gate's respiratory-rate statistic is the two-night merged z (z_t + z_{t−1}) / √2, the
///   single-night z when the night before has none (T33d's carried candidate; C4b).
/// - `baselineFallbackWindowStart`: when rows t−21…t−7 hold fewer than 10 valid nights, the robust baseline of every acute channel
///   uses rows t−s…t−7 (C5, s = 35).
/// - `r0Multiplier`: the confirmation threshold's multiplier on every R0 night (C6, 1.25); nil = the per-label multipliers.
/// - `thresholdScale`: each calibrated h × m on top of `AcuteTuning.thresholdScale` (the family's way to buy back its budget).
public struct AppleAcuteParts: Sendable, Hashable {

    /// The route's red either replaces the confirmation's red (C1) or is added to it (C2).
    public enum RouteMode: String, Sendable, Hashable {
        /// C1: the CUSUM runs as now (its statistic and freeze signal), but a confirmation is never red; the red is the route's.
        case replace
        /// C2: the red is the confirmation's red or the route's.
        case beside
    }

    /// The route's red rule (section 4.1): `nights` calendar-consecutive route-elevated rows at δ = `delta` bpm, fired once on the
    /// night the run reaches `nights`.
    public struct Route: Sendable, Hashable {
        public let delta: Double
        public let nights: Int
        public let mode: RouteMode

        public init(delta: Double, nights: Int = EngineParameters.AppleAcuteGap.routeNights, mode: RouteMode) {
            precondition(delta.isFinite && delta > 0, "the route's δ must be positive and finite, got \(delta)")
            precondition(nights >= 1, "a route red needs at least one elevated night")
            self.delta = delta
            self.nights = nights
            self.mode = mode
        }
    }

    public let route: Route?
    public let coGateDelta: Double?
    public let gateCountsHotNightSkin: Bool
    public let gateMergesRespiratoryNights: Bool
    public let baselineFallbackWindowStart: Int?
    public let r0Multiplier: Double?
    public let thresholdScale: Double

    public init(
        route: Route? = nil, coGateDelta: Double? = nil, gateCountsHotNightSkin: Bool = false, gateMergesRespiratoryNights: Bool = false,
        baselineFallbackWindowStart: Int? = nil, r0Multiplier: Double? = nil, thresholdScale: Double = 1
    ) {
        precondition(thresholdScale.isFinite && thresholdScale > 0, "thresholdScale must be positive and finite, got \(thresholdScale)")
        precondition(coGateDelta.map { $0.isFinite && $0 > 0 } ?? true, "the co-gate's δ must be positive and finite")
        precondition(
            baselineFallbackWindowStart.map { $0 > EngineParameters.Baseline.lagStartDays } ?? true,
            "the fallback window must reach further back than t−\(EngineParameters.Baseline.lagStartDays)"
        )
        precondition(r0Multiplier.map { $0.isFinite && $0 > 0 } ?? true, "the R0 multiplier must be positive and finite")
        self.route = route
        self.coGateDelta = coGateDelta
        self.gateCountsHotNightSkin = gateCountsHotNightSkin
        self.gateMergesRespiratoryNights = gateMergesRespiratoryNights
        self.baselineFallbackWindowStart = baselineFallbackWindowStart
        self.r0Multiplier = r0Multiplier
        self.thresholdScale = thresholdScale
    }

    /// Every part off: ModelEngine 2.19.0.
    public static let production = AppleAcuteParts()

    /// The parts that apply to `profile`: these on an Apple Watch profile, `.production` on a WHOOP-format one (hypothesis H1).
    public func applying(to profile: UserProfile) -> AppleAcuteParts {
        profile.nightSource == .appleWatch ? self : .production
    }

    /// The gate is not production's (C4a, C4b, C4c): `EngineRunner` keeps `AppleGateMemory` for it.
    public var changesGate: Bool { gateCountsHotNightSkin || gateMergesRespiratoryNights }

    /// The preregistration's tie count (section 9): each of the route, the co-gate, C4a, C4b, C5, C6 and m ≠ 1 counts one.
    public var changedParts: Int {
        var parts = 0
        if route != nil { parts += 1 }
        if coGateDelta != nil { parts += 1 }
        if gateCountsHotNightSkin { parts += 1 }
        if gateMergesRespiratoryNights { parts += 1 }
        if baselineFallbackWindowStart != nil { parts += 1 }
        if r0Multiplier != nil { parts += 1 }
        if thresholdScale != 1 { parts += 1 }
        return parts
    }
}

/// The plain sleeping-RHR rule of the Apple acute-gap candidates (preregistration section 4.1). Stateless: it reads only the rows and
/// the relabels as of the night it runs, so incremental equals full replay without a snapshot field.
///
/// - Route baseline M_t: the median of the sleeping RHR of rows t−63…t−7 that are detector-eligible (scored, not a calibration
///   night), carry a sleeping RHR and whose effective labels (row labels ∪ relabels) are disjoint from
///   `EngineParameters.Baseline.excludedLabels`; at least 14 such rows, otherwise none. An even count takes the mean of the two middle
///   values. The window starts no earlier than row 0 and, as the lagged baseline's, no earlier than the latest hardware change
///   (`HardwareChangeFloor`).
/// - Route-elevated row r: detector-eligible, a sleeping RHR ≥ M_r + δ, each row against its own baseline (a row without M_r is not
///   elevated). R0 labels do not matter.
/// - Route red at night t: rows t − n + 1 … t are route-elevated (rows are calendar days, so a row without a sleeping RHR breaks the
///   run) and row t − n is not: the red fires once, on the night the run reaches n.
public enum AppleAcuteRoute {

    private typealias P = EngineParameters.AppleAcuteGap

    /// M_t, or nil.
    public static func baseline(rows: [FeatureRow], at t: Int, relabels: [Int: ContextLabel]) -> Double? {
        guard rows.indices.contains(t) else { return nil }
        let upper = t - P.routeWindowEndDays
        let floor = HardwareChangeFloor.index(rows: rows, at: t, lookback: P.routeWindowStartDays)
        let lower = max(0, t - P.routeWindowStartDays, floor)
        guard lower <= upper else { return nil }
        var values: [Double] = []
        values.reserveCapacity(upper - lower + 1)
        for r in lower...upper {
            let row = rows[r]
            guard row.isDetectorEligible, let rhr = row.sleepRHR else { continue }
            var labels = row.labels
            if let relabel = relabels[r] {
                labels.insert(relabel)
            }
            guard labels.isDisjoint(with: EngineParameters.Baseline.excludedLabels) else { continue }
            values.append(rhr)
        }
        guard values.count >= P.routeMinimumRows else { return nil }
        return DeterministicStats.median(values)
    }

    /// Row r is route-elevated at δ.
    public static func isElevated(rows: [FeatureRow], at r: Int, relabels: [Int: ContextLabel], delta: Double) -> Bool {
        guard rows.indices.contains(r), rows[r].isDetectorEligible, let rhr = rows[r].sleepRHR,
              let median = baseline(rows: rows, at: r, relabels: relabels) else { return false }
        return rhr >= median + delta
    }

    /// The route fires its red at night t: rows t − n + 1 … t route-elevated, row t − n not.
    public static func isRed(rows: [FeatureRow], at t: Int, relabels: [Int: ContextLabel], route: AppleAcuteParts.Route) -> Bool {
        let first = t - route.nights + 1
        guard first >= 0 else { return false }
        for r in stride(from: t, through: first, by: -1) {
            guard isElevated(rows: rows, at: r, relabels: relabels, delta: route.delta) else { return false }
        }
        return !isElevated(rows: rows, at: first - 1, relabels: relabels, delta: route.delta)
    }

    /// The co-gate (C3): the confirming row t and the two before are all route-elevated at δ.
    public static func coGateOpen(rows: [FeatureRow], at t: Int, relabels: [Int: ContextLabel], delta: Double) -> Bool {
        let first = t - EngineParameters.AppleAcuteGap.coGateNights + 1
        guard first >= 0 else { return false }
        for r in stride(from: t, through: first, by: -1) {
            guard isElevated(rows: rows, at: r, relabels: relabels, delta: delta) else { return false }
        }
        return true
    }
}

/// The secondary gate's memory under the Apple gate parts (C4a, C4b, C4c; `AppleAcuteParts.changesGate`): the last row whose gate
/// evidence, as those parts define it, reached `EngineParameters.CUSUM.secondaryGateZ`, and the last respiratory-rate z with its row
/// (the merged statistic reads the night before). Written only while a gate part is on (`EngineSnapshot.appleGateMemory`; nil
/// otherwise, so a production snapshot's JSON has no such key). Like the production gate's memory it is a calendar fact: neither
/// reset clears it (the gate looks back three nights and expires by itself).
public struct AppleGateMemory: Sendable, Equatable, Codable {
    /// The last row with gate evidence ≥ 2.
    public var lastElevatedDay: Int?
    /// The last row with a respiratory-rate baseline z, and that z.
    public var lastRespiratoryDay: Int?
    public var lastRespiratoryZ: Double?

    public init(lastElevatedDay: Int? = nil, lastRespiratoryDay: Int? = nil, lastRespiratoryZ: Double? = nil) {
        self.lastElevatedDay = lastElevatedDay
        self.lastRespiratoryDay = lastRespiratoryDay
        self.lastRespiratoryZ = lastRespiratoryZ
    }

    /// The gate's respiratory-rate statistic at row t: the merged z (z_t + z_{t−1}) / √2 when `merges` and row t − 1 has a z, else
    /// z_t; nil without z_t. Read before `record` updates the memory for row t.
    public func respiratoryStatistic(z: Double?, at t: Int, merges: Bool) -> Double? {
        guard let z else { return nil }
        guard merges, lastRespiratoryDay == t - 1, let previous = lastRespiratoryZ else { return z }
        return (z + previous) / 2.0.squareRoot()
    }

    /// Records row t: its evidence (the respiratory statistic ≥ 2, or skin-temperature z ≥ 2 on a night that is not an R4 hot night,
    /// or on any night when `countsHotNightSkin`), then its respiratory-rate z for the next night.
    public mutating func record(
        respiratoryZ: Double?, skinTempZ: Double?, isHotNight: Bool, at t: Int, parts: AppleAcuteParts
    ) {
        let gate = EngineParameters.CUSUM.secondaryGateZ
        let respiratory = respiratoryStatistic(z: respiratoryZ, at: t, merges: parts.gateMergesRespiratoryNights)
        let skinCounts = parts.gateCountsHotNightSkin || !isHotNight
        let skin = skinCounts ? skinTempZ : nil
        if (respiratory.map { $0 >= gate } ?? false) || (skin.map { $0 >= gate } ?? false) {
            lastElevatedDay = t
        }
        if let respiratoryZ {
            lastRespiratoryDay = t
            lastRespiratoryZ = respiratoryZ
        }
    }

    /// The gate is open at row t: evidence on the night or the `secondaryGateNights − 1` nights before.
    public func isOpen(at t: Int) -> Bool {
        lastElevatedDay.map { t - $0 < EngineParameters.CUSUM.secondaryGateNights } ?? false
    }
}
