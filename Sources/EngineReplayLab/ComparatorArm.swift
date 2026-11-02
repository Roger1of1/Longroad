import Foundation

/// A row of AC-1's comparison (preregistration `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`): Longroad's
/// production acute rule, or one cell of an external arm's preregistered grid (section 3, fixed before any run).
public enum ComparatorArm: Sendable, Hashable, Comparable {
    /// The production engine's red (`DayTrace.cusumIsRed`; section 2.3). Not swept.
    case longroad
    case nightSignal(NightSignalArm.Settings)
    case cusum(RHRCuSumArm.Settings)

    /// The four one-parameter families of the grid.
    public enum Family: String, Sendable, CaseIterable, Comparable {
        case nightSignalTwoNights
        case nightSignalThreeNights
        case cusumShortTerm
        case cusumLongTerm

        public static func < (lhs: Family, rhs: Family) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }

        public var title: String {
            switch self {
            case .nightSignalTwoNights: "NightSignal-style, n = 2"
            case .nightSignalThreeNights: "NightSignal-style, n = 3"
            case .cusumShortTerm: "CuSum, q = 0.90"
            case .cusumLongTerm: "CuSum, q = 0.99"
            }
        }

        /// The family's cells, in the order of their swept parameter (δ or m ascending).
        public var cells: [ComparatorArm] {
            switch self {
            case .nightSignalTwoNights: ComparatorArm.nightSignalDeltas.map { .nightSignal(.init(redDelta: $0, nights: 2)) }
            case .nightSignalThreeNights: ComparatorArm.nightSignalDeltas.map { .nightSignal(.init(redDelta: $0, nights: 3)) }
            case .cusumShortTerm: ComparatorArm.cusumMultipliers.map { .cusum(.init(referenceQuantile: 0.90, thresholdMultiplier: $0)) }
            case .cusumLongTerm: ComparatorArm.cusumMultipliers.map { .cusum(.init(referenceQuantile: 0.99, thresholdMultiplier: $0)) }
            }
        }
    }

    /// Preregistered δ (bpm) for both NightSignal families.
    public static let nightSignalDeltas: [Double] = [3, 4, 5, 6, 7, 8, 9, 10]
    /// Preregistered m for both CuSum families.
    public static let cusumMultipliers: [Double] = [0.5, 1, 1.5, 2, 3, 4, 6, 8]

    /// Every row of the comparison: Longroad, then the 32 cells family by family.
    public static let catalog: [ComparatorArm] = [.longroad] + Family.allCases.flatMap(\.cells)

    /// The published cells (section 3).
    public static let published: [ComparatorArm] = [
        .nightSignal(.published), .cusum(.shortTerm), .cusum(.longTerm),
    ]

    public var family: Family? {
        switch self {
        case .longroad: nil
        case .nightSignal(let settings): settings.nights == 2 ? .nightSignalTwoNights : .nightSignalThreeNights
        case .cusum(let settings): settings.referenceQuantile == 0.90 ? .cusumShortTerm : .cusumLongTerm
        }
    }

    public var isPublished: Bool { Self.published.contains(self) }

    /// The tie rule's nearness to the published cell (section 3): NightSignal by |δ − 4|, then n = 2 first, then the smaller δ; CuSum
    /// by |m − 1|, then q = 0.90 first, then the smaller m. Smaller is nearer.
    var nearness: (Double, Int, Double) {
        switch self {
        case .longroad: (0, 0, 0)
        case .nightSignal(let settings):
            (abs(settings.redDelta - NightSignalArm.Settings.published.redDelta), settings.nights == 2 ? 0 : 1, settings.redDelta)
        case .cusum(let settings):
            (abs(settings.thresholdMultiplier - 1), settings.referenceQuantile == 0.90 ? 0 : 1, settings.thresholdMultiplier)
        }
    }

    /// Table order: the catalog's.
    public static func < (lhs: ComparatorArm, rhs: ComparatorArm) -> Bool {
        (catalog.firstIndex(of: lhs) ?? catalog.count) < (catalog.firstIndex(of: rhs) ?? catalog.count)
    }

    public var title: String {
        func number(_ value: Double) -> String {
            value.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")).grouping(.never))
        }
        switch self {
        case .longroad:
            return "Longroad (production acute rule)"
        case .nightSignal(let settings):
            return "NightSignal-style δ \(number(settings.redDelta)) bpm, n \(settings.nights)" + (isPublished ? " (published)" : "")
        case .cusum(let settings):
            let published = self == .cusum(.shortTerm) ? " (published, short-term)" : self == .cusum(.longTerm) ? " (published, long-term)" : ""
            let quantile = settings.referenceQuantile.formatted(
                .number.precision(.fractionLength(2)).locale(Locale(identifier: "en_US_POSIX")).grouping(.never)
            )
            return "CuSum q \(quantile), m \(number(settings.thresholdMultiplier))" + published
        }
    }
}

/// The red rows of every arm on one run (indices into `days`). An external arm's red counts only on rows where the run's own
/// confirmation layer is active (preregistration section 5, the exposure), while the arm itself runs from the first night.
/// Settings-independent work (the series, the streaming median, the residuals, one statistic path per reference quantile) is done
/// once per run.
public enum ComparatorRedRows {

    public static func redRows(days: [DayTrace], arms: [ComparatorArm] = ComparatorArm.catalog) -> [ComparatorArm: [Int]] {
        let series = ComparatorNight.series(days)
        var result: [ComparatorArm: [Int]] = [:]
        var baselines: [Double?]?
        var residuals: [Double?]?
        var statistics: [Double: [RHRCuSumArm.Night]] = [:]
        func counted(_ alerts: [ComparatorAlert]) -> [Int] {
            days.indices.filter { alerts[$0] == .red && days[$0].layers.acuteCUSUM }
        }
        for arm in arms {
            switch arm {
            case .longroad:
                result[arm] = days.indices.filter { days[$0].cusumIsRed }
            case .nightSignal(let settings):
                let medians = baselines ?? NightSignalArm.baselines(series)
                baselines = medians
                result[arm] = counted(NightSignalArm.alerts(series, baselines: medians, settings: settings))
            case .cusum(let settings):
                let z = residuals ?? RHRCuSumArm.residuals(series)
                residuals = z
                let path = statistics[settings.referenceQuantile]
                    ?? RHRCuSumArm.statistics(series, residuals: z, referenceQuantile: settings.referenceQuantile)
                statistics[settings.referenceQuantile] = path
                result[arm] = counted(RHRCuSumArm.alerts(series, nights: path, thresholdMultiplier: settings.thresholdMultiplier))
            }
        }
        return result
    }
}
