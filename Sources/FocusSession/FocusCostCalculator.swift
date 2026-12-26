import Foundation
import VitalsCore

/// 专注成本四量与那一句话（规格 10.5「这段花了身体多少」）：纯函数，输入是会话状态、会话期间的心率桶与 HR_base。
///
/// 会话窗 = `[start, cutoff)`，cutoff = min(until, end, 兜底)；「会话桶」= 起点落在窗内的桶（桶粒度 5 min，起点对齐由调用方定）。
/// 三个心率量在样本不足时是 nil 而不是 0（`FocusCost` 注释）。
public enum FocusCostCalculator {

    // MARK: - 四量

    public static func cost(session: FocusSessionState, buckets: [HeartRateBucket], baseline: Double, until: Date) -> FocusCost {
        let cutoff = min(until, session.end ?? until, session.timeoutDate)
        let completed = FocusSessionMachine.completedSegments(session, until: cutoff)
        let seatedSeconds = completed.lazy.filter { $0.kind == .reading }.map(\.duration).reduce(0, +)
        let seatedMinutes = Int((seatedSeconds / 60).rounded())

        let inWindow = buckets
            .filter { $0.start >= session.start && $0.start < cutoff }
            .sorted { $0.start < $1.start }
        let observed = inWindow.compactMap { bucket -> (start: Date, hr: Double)? in
            guard let hr = bucket.meanHR, hr.isFinite else { return nil }
            return (bucket.start, hr)
        }
        let coverage = inWindow.isEmpty ? 0 : Double(observed.count) / Double(inWindow.count)

        return FocusCost(
            elevationBPM: elevation(observed: observed, baseline: baseline),
            slopePer10Min: slope(observed: observed),
            recoveryMinutes: recovery(segments: completed, observed: observed, baseline: baseline, cutoff: cutoff),
            seatedMinutes: seatedMinutes,
            hrCoverage: coverage
        )
    }

    /// 高多少：有心率桶的均值 − HR_base；无桶 nil。
    private static func elevation(observed: [(start: Date, hr: Double)], baseline: Double) -> Double? {
        DeterministicStats.mean(observed.map(\.hr)).map { $0 - baseline }
    }

    /// 一路往上：心率对时间的最小二乘斜率，换算成 bpm / 10 min；少于 3 桶或时间无跨度 nil。
    private static func slope(observed: [(start: Date, hr: Double)]) -> Double? {
        guard observed.count >= FocusConstants.Cost.minimumSlopeBuckets, let origin = observed.first?.start else { return nil }
        let xs = observed.map { $0.start.timeIntervalSince(origin) / FocusConstants.Cost.slopeUnit }
        let ys = observed.map(\.hr)
        guard let meanX = DeterministicStats.mean(xs), let meanY = DeterministicStats.mean(ys) else { return nil }
        var sxx = 0.0, sxy = 0.0
        for (x, y) in zip(xs, ys) {
            sxx += (x - meanX) * (x - meanX)
            sxy += (x - meanX) * (y - meanY)
        }
        guard sxx > 0 else { return nil }
        return sxy / sxx
    }

    /// 走动后回落：每个已完整走完的走动段，从段终点起看后续桶（到下一个走动段起点或 cutoff 为止），首个均值 ≤ HR_base + 5 的桶，
    /// 分钟数 = 桶起点 − 段终点；多段取均值。窗内有心率但始终没回落且已观察超过 10 分钟 → 取最后一个有心率桶的终点作下界
    ///（「落得慢」成立）；观察不足 10 分钟就没回落的段不计；没有可计的段 nil。
    private static func recovery(segments: [Segment], observed: [(start: Date, hr: Double)], baseline: Double, cutoff: Date) -> Double? {
        let target = baseline + FocusConstants.Cost.recoveryTargetAboveBase
        let walks = segments.indices.filter { segments[$0].kind == .walking }
        var minutes: [Double] = []
        for walkIndex in walks {
            let walk = segments[walkIndex]
            guard walk.end < cutoff else { continue }   // 走动段被截断（会话在走动中结束）不算回落
            let windowEnd = segments[(walkIndex + 1)...].first { $0.kind == .walking }?.start ?? cutoff
            let window = observed.filter { $0.start >= walk.end && $0.start < windowEnd }
            if let first = window.first(where: { $0.hr <= target }) {
                minutes.append(first.start.timeIntervalSince(walk.end) / 60)
            } else if let last = window.last {
                let lowerBound = last.start.addingTimeInterval(FocusConstants.Cost.bucketLength).timeIntervalSince(walk.end) / 60
                if lowerBound > FocusConstants.Cost.recoveryNormalMax {
                    minutes.append(lowerBound)
                }
            }
        }
        return DeterministicStats.mean(minutes)
    }

    // MARK: - 句子

    /// The one sentence a session ends with, on the end sheet, on the Lock Screen's card and in the Shortcuts reply (25 December 2026, D-UI-28):
    /// "You focused for 1h 35m" for the reading minutes (`FocusCost.seatedMinutes`; the walks are not in it), "You worked out for 45 min" for
    /// a workout, from start to end. Empty for a session that has not ended, and for one of under a minute.
    ///
    /// Nothing here comes from the heart rate: those numbers are behind the end sheet's closed row (`SessionEndFacts`), so a locked phone may
    /// show the sentence.
    public static func sentence(session: FocusSessionState, cost: FocusCost, language: CopyLanguage) -> String {
        guard let end = session.end, end.timeIntervalSince(session.start) >= 60 else { return "" }
        let minutes: Int
        let copy: LocalizedCopy
        switch session.kind {
        case .reading:
            minutes = cost.seatedMinutes
            copy = FocusConstants.EndSentence.focused
        case .exercise:
            minutes = Int((end.timeIntervalSince(session.start) / 60).rounded())
            copy = FocusConstants.EndSentence.workedOut
        }
        guard minutes >= 1 else { return "" }
        return copy.text(language, ["length": length(minutes: minutes, language: language)])
    }

    /// A length of time as the pages and the widget write it: "45 min", from an hour on "1h 35m", "2h".
    public static func length(minutes: Int, language: CopyLanguage) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        let copy: LocalizedCopy
        if hours == 0 {
            copy = FocusConstants.EndSentence.minutes
        } else if rest == 0 {
            copy = FocusConstants.EndSentence.hours
        } else {
            copy = FocusConstants.EndSentence.hoursAndMinutes
        }
        return copy.text(language, ["hours": String(hours), "minutes": String(rest)])
    }
}
