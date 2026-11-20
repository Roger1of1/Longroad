import Foundation

/// The range choice on the Recovery page's nights chart (product v3: the mock's "7 / 28 / 90"). Which nights a range draws, how
/// many dots (a long range thins them and keeps the 7-night line), where the axis days go, and when a range asks for more nights
/// than exist (the caption then says "12 of 90 nights" and the chart draws what there is). Pure: counts and indices only, so the
/// view lays the nights out and the rules are tested in the cloud's probe package. 28 is the default and its rules reproduce what
/// the chart drew before the choice existed (every dot, the first, middle and last night on the axis).
public enum ChartRange: Int, CaseIterable, Sendable, Equatable {
    case week = 7
    case month = 28
    case quarter = 90

    /// The range the page opens on.
    public static let standard: ChartRange = .month

    /// How many nights the range asks for.
    public var nights: Int { rawValue }

    /// Whether the range needs more nights than the page reads when it opens (the 28 of `HomeReadoutsModel.hrvChartNights`):
    /// its series is read lazily, the first time the range is chosen.
    public func needsLongerSeries(loaded: Int) -> Bool { nights > loaded }

    /// The indices of the nights this range draws out of `count` nights ending at the latest: the last `nights` of them, or all
    /// when fewer exist.
    public func window(count: Int) -> Range<Int> {
        guard count > 0 else { return 0..<0 }
        return max(count - nights, 0)..<count
    }

    /// Whether fewer nights exist than the range asks for (the caption's stamp then reads "`shown` of `nights` nights").
    public func isShort(count: Int) -> Bool { count < nights }

    /// How many nights the range draws out of `count`.
    public func shown(count: Int) -> Int { window(count: count).count }

    // MARK: - Nights with values (outside review A-4, 20 November 2026)

    /// The nights a range draws out of a series with one point a day, empty ones included (`hasData`, oldest first: whether the
    /// night has a value or a 7-night value): its window, less the empty nights before the first with data. A person with 12
    /// nights in the last 90 sees those 12, not a chart 87 % blank. Empty nights after the first with data stay: they are gaps.
    public func drawn(hasData: [Bool]) -> Range<Int> {
        let window: Range<Int> = window(count: hasData.count)
        guard let first = window.first(where: { hasData[$0] }) else { return window.upperBound..<window.upperBound }
        return first..<window.upperBound
    }

    /// Where the longer series stands for a range (`HomeReadoutsModel.longHRVSeriesState(for:)`).
    public enum LongSeries: Sendable, Equatable {
        /// The range is within the nights the page reads when it opens.
        case notNeeded
        /// On its way (the shorter nights stay on the chart meanwhile).
        case reading
        case read
        /// Asked for and not there: the store has none, or the read failed.
        case unavailable
    }

    /// What the stamp under the caption says.
    public enum Stamp: Sendable, Equatable {
        /// The first and the last drawn night's days ("Sep 12 – Oct 9"): every night of the range has a value.
        case span
        /// "12 of 90 nights": fewer nights with a value than the range asks for.
        case partial(valued: Int)
        /// "Reading 90 nights…": the longer series is on its way.
        case reading
        /// The longer series could not be read; the chart still shows the `shown` nights it had.
        case unavailable(shown: Int)
    }

    /// The stamp for a range drawing nights of which `valued` have a value of their own (a night without one is no night of data,
    /// though the series has a point for it), with the longer series in `longSeries`.
    public func stamp(valued: Int, longSeries: LongSeries) -> Stamp {
        switch longSeries {
        case .reading: .reading
        case .unavailable: .unavailable(shown: valued)
        case .notNeeded, .read: valued < nights ? .partial(valued: valued) : .span
        }
    }

    /// The most dots the chart draws before it thins them (28 nights draw every one).
    public static let maxDots: Int = 45

    /// The indices (0 ..< `count`, within the drawn nights) that keep a dot: all of them up to `maxDots`, else every n-th one
    /// counted back from the latest night, so the latest always has its dot. The 7-night line is not thinned: it draws every night.
    public static func dotIndices(count: Int, maxDots: Int = ChartRange.maxDots) -> [Int] {
        guard count > 0 else { return [] }
        guard maxDots > 0, count > maxDots else { return Array(0..<count) }
        let stride: Int = (count + maxDots - 1) / maxDots
        var kept: [Int] = []
        var index: Int = count - 1
        while index >= 0 {
            kept.append(index)
            index -= stride
        }
        return kept.reversed()
    }

    /// Where a day label sits on the axis.
    public enum Place: Sendable, Equatable {
        case leading
        case center
        case trailing
    }

    /// One day label under the chart: the night's index within the drawn nights, and where it is anchored.
    public struct AxisPick: Sendable, Equatable {
        public let index: Int
        public let place: Place

        public init(index: Int, place: Place) {
            self.index = index
            self.place = place
        }
    }

    /// The nights whose days are printed under the chart: the first, the middle and the last (two nights: the first and the
    /// last; one: that one, in the middle).
    public static func axisPicks(count: Int) -> [AxisPick] {
        switch count {
        case ..<1: return []
        case 1: return [AxisPick(index: 0, place: .center)]
        case 2: return [AxisPick(index: 0, place: .leading), AxisPick(index: 1, place: .trailing)]
        default:
            return [
                AxisPick(index: 0, place: .leading), AxisPick(index: count / 2, place: .center),
                AxisPick(index: count - 1, place: .trailing),
            ]
        }
    }
}
