import Foundation
import ModelEngine

/// One cell of the Apple acute-gap grid (preregistration `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, section 4.2,
/// approved by Roger on 3 November 2026; Stage A, lab only): the production acute layer plus a set of `AppleAcuteParts`, which the
/// engine reads on Apple Watch profiles only. Every cell runs the engine (`UserReplay.run` with `tuning`), so every output is exact.
public struct AppleAcuteGapCell: Sendable, Hashable, Comparable {

    /// The preregistration's families. C7 (DQ-1's coverage gate) is registered but not runnable (the lab has no heart-rate coverage
    /// model), so it has no case here and no cell.
    public enum Family: String, Sendable, CaseIterable, Comparable {
        case c0, c1, c2, c3, c4a, c4b, c4c, c5, c6
        /// The registered combination step's cells (section 4.2, "Combination").
        case combination

        public static func < (lhs: Family, rhs: Family) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }

        /// The tie rule's family order (section 9): C4 < C6 < C5 < C3 < C2 < C1, smaller engine change first. C0 is no candidate;
        /// a combination, which holds two or more families' parts, comes after C1 (the document does not rank it; it is the larger
        /// change).
        var tieRank: Int {
            switch self {
            case .c0: 0
            case .c4a, .c4b, .c4c: 1
            case .c6: 2
            case .c5: 3
            case .c3: 4
            case .c2: 5
            case .c1: 6
            case .combination: 7
            }
        }

        public var title: String {
            switch self {
            case .c0: "C0 production"
            case .c1: "C1 plain RHR rule instead of the confirmation's red"
            case .c2: "C2 route beside the confirmation"
            case .c3: "C3 sleeping-RHR co-gate"
            case .c4a: "C4a gate counts hot-night skin temperature"
            case .c4b: "C4b two-night merged respiratory-rate gate"
            case .c4c: "C4c C4a and C4b"
            case .c5: "C5 baseline fallback window"
            case .c6: "C6 R0 multiplier 1.25"
            case .combination: "Combination"
            }
        }
    }

    public let family: Family
    public let parts: AppleAcuteParts
    /// A combination's component cells (one per family); empty for a single cell.
    public let components: [AppleAcuteGapCell]

    init(family: Family, parts: AppleAcuteParts, components: [AppleAcuteGapCell] = []) {
        self.family = family
        self.parts = parts
        self.components = components
    }

    /// The engine's tuning: production plus the parts.
    public var tuning: AcuteTuning { AcuteTuning.production.with(apple: parts) }

    /// δ of the route or the co-gate (the tie rule's "stricter cell"); nil for the other families.
    public var delta: Double? { parts.route?.delta ?? parts.coGateDelta }
    public var m: Double { parts.thresholdScale }
    public var changedParts: Int { parts.changedParts }

    /// The cell's id, also what `--selected` takes: `C0`, `C1-d5`, `C2-d6-m1.25`, `C4b-m1`, a combination
    /// `K[C2-d6-m1+C5-m1.1]-m1.2`.
    public var id: String {
        switch family {
        case .c0: return "C0"
        case .combination:
            return "K[" + components.map(\.id).joined(separator: "+") + "]-m" + Self.number(m)
        case .c1:
            return "C1-d" + Self.number(delta ?? 0)
        case .c2, .c3:
            return family.rawValue.uppercased() + "-d" + Self.number(delta ?? 0) + "-m" + Self.number(m)
        case .c4a, .c4b, .c4c, .c5, .c6:
            return "C" + family.rawValue.dropFirst() + "-m" + Self.number(m)
        }
    }

    /// A line for the tables: the id and the parts in words.
    public var title: String {
        switch family {
        case .c0: return "C0 (production, ModelEngine \(ModelEngine.version))"
        case .combination:
            return id + " (" + components.map(\.family.rawValue).joined(separator: " + ").uppercased() + ")"
        default:
            return id
        }
    }

    public static func < (lhs: AppleAcuteGapCell, rhs: AppleAcuteGapCell) -> Bool {
        let left = (lhs.family, catalogIndex(lhs))
        let right = (rhs.family, catalogIndex(rhs))
        if left.0 != right.0 { return left.0 < right.0 }
        if left.1 != right.1 { return left.1 < right.1 }
        return lhs.id < rhs.id
    }

    private static func catalogIndex(_ cell: AppleAcuteGapCell) -> Int {
        grid.firstIndex(of: cell) ?? grid.count
    }

    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")).grouping(.never))
    }

    // MARK: - The grid (section 4.2, fixed before any run)

    public static let c0 = AppleAcuteGapCell(family: .c0, parts: .production)

    /// The 20 runnable cells, family by family, δ then m ascending.
    public static let candidates: [AppleAcuteGapCell] = {
        typealias Parts = AppleAcuteParts
        let fallback = EngineParameters.AppleAcuteGap.baselineFallbackWindowStartDays
        let r0 = EngineParameters.AppleAcuteGap.uniformR0Multiplier
        var cells: [AppleAcuteGapCell] = []
        for delta in [5.0, 6, 7] {
            cells.append(.init(family: .c1, parts: Parts(route: .init(delta: delta, mode: .replace))))
        }
        for delta in [6.0, 7] {
            for m in [1.0, 1.25] {
                cells.append(.init(family: .c2, parts: Parts(route: .init(delta: delta, mode: .beside), thresholdScale: m)))
            }
        }
        for delta in [4.0, 5] {
            for m in [1.0, 1.15] {
                cells.append(.init(family: .c3, parts: Parts(coGateDelta: delta, thresholdScale: m)))
            }
        }
        for m in [1.0, 1.1] {
            cells.append(.init(family: .c4a, parts: Parts(gateCountsHotNightSkin: true, thresholdScale: m)))
        }
        cells.append(.init(family: .c4b, parts: Parts(gateMergesRespiratoryNights: true)))
        for m in [1.0, 1.1] {
            cells.append(.init(family: .c4c, parts: Parts(gateCountsHotNightSkin: true, gateMergesRespiratoryNights: true, thresholdScale: m)))
        }
        for m in [1.0, 1.1] {
            cells.append(.init(family: .c5, parts: Parts(baselineFallbackWindowStart: fallback, thresholdScale: m)))
        }
        for m in [1.0, 1.1] {
            cells.append(.init(family: .c6, parts: Parts(r0Multiplier: r0, thresholdScale: m)))
        }
        return cells
    }()

    /// C0 and the 20 candidates.
    public static let grid: [AppleAcuteGapCell] = [c0] + candidates

    /// The combination step's four slots (section 4.2): C2 or C3, C4, C5, C6.
    public enum Slot: String, Sendable, CaseIterable {
        case route, gate, fallback, r0

        public var families: Set<Family> {
            switch self {
            case .route: [.c2, .c3]
            case .gate: [.c4a, .c4b, .c4c]
            case .fallback: [.c5]
            case .r0: [.c6]
            }
        }

        public var title: String {
            switch self {
            case .route: "C2 or C3"
            case .gate: "C4"
            case .fallback: "C5"
            case .r0: "C6"
            }
        }
    }

    /// The combined cell of `components` (one per slot) at `m`: the route or co-gate of the C2 / C3 component, the gate parts of
    /// the C4 one, C5's fallback, C6's multiplier.
    public static func combination(of components: [AppleAcuteGapCell], m: Double) -> AppleAcuteGapCell {
        var route: AppleAcuteParts.Route?
        var coGate: Double?
        var hotSkin = false
        var merged = false
        var fallback: Int?
        var r0: Double?
        for component in components {
            let parts = component.parts
            route = route ?? parts.route
            coGate = coGate ?? parts.coGateDelta
            hotSkin = hotSkin || parts.gateCountsHotNightSkin
            merged = merged || parts.gateMergesRespiratoryNights
            fallback = fallback ?? parts.baselineFallbackWindowStart
            r0 = r0 ?? parts.r0Multiplier
        }
        let parts = AppleAcuteParts(
            route: route, coGateDelta: coGate, gateCountsHotNightSkin: hotSkin, gateMergesRespiratoryNights: merged,
            baselineFallbackWindowStart: fallback, r0Multiplier: r0, thresholdScale: m
        )
        return AppleAcuteGapCell(family: .combination, parts: parts, components: components)
    }

    /// The combination's two values of m: the largest of its components' m, and that + 0.1 (on the hundredths grid, so that the
    /// id's decimal reads back as the same `Double`).
    public static func combinationScales(of components: [AppleAcuteGapCell]) -> [Double] {
        let largest = components.map(\.m).max() ?? 1
        let hundredths = Int((largest * 100).rounded())
        return [Double(hundredths) / 100, Double(hundredths + 10) / 100]
    }

    /// The cell an id names (`id`'s grammar), or nil.
    public static func cell(id: String) -> AppleAcuteGapCell? {
        if let single = grid.first(where: { $0.id == id }) { return single }
        guard id.hasPrefix("K["), let close = id.range(of: "]-m") else { return nil }
        let inner = id[id.index(id.startIndex, offsetBy: 2)..<close.lowerBound]
        guard let m = Double(id[close.upperBound...]) else { return nil }
        let names = inner.split(separator: "+").map(String.init)
        let found = names.compactMap { name in candidates.first { $0.id == name } }
        guard found.count == names.count, found.count >= 2 else { return nil }
        let cell = combination(of: found, m: m)
        return cell.id == id ? cell : nil
    }
}
