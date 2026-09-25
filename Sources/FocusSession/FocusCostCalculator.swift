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

    /// 拼接顺序 坐了 N 分钟 → 心率 X → 起身后 Y；斜率成立时「一路往上」替代 X；覆盖 < 60% 只说坐了多久；无走动回落则省；
    /// 字数（字母与数字）超过该语言的上限（中文 20、英文 40）按尾段丢弃。没什么可说时返回空串（如覆盖不足的运动会话）。
    /// 英文句首大写（「坐了多久」缺席时句子从心率或回落开始）。语言由调用方给（阶段 5 copy-en）。
    public static func sentence(_ cost: FocusCost, language: CopyLanguage) -> String {
        typealias W = FocusConstants.Cost.Wording
        var clauses: [String] = []
        if cost.seatedMinutes > 0 {
            clauses.append(W.seated.text(language, ["minutes": String(cost.seatedMinutes)]))
        }
        if cost.hasSufficientHRCoverage {
            if let slope = cost.slopePer10Min, slope > FocusConstants.Cost.slopeThresholdPer10Min {
                clauses.append(W.rising.text(language))
            } else if let elevation = cost.elevationBPM {
                clauses.append(elevationWording(elevation).text(language))
            }
            if let recovery = cost.recoveryMinutes {
                clauses.append(recoveryWording(recovery).text(language))
            }
        }
        let separator = W.separator.text(language)
        while clauses.count > 1,
              characterCount(clauses.joined(separator: separator)) > FocusConstants.Cost.maxSentenceLength(language) {
            clauses.removeLast()
        }
        let sentence = clauses.joined(separator: separator)
        guard language == .en, let first = sentence.first else { return sentence }
        return first.uppercased() + sentence.dropFirst()
    }

    /// 高多少分档：≤ 5 跟平时一样；(5, 15] 略高；> 15 高不少。
    static func elevationWording(_ elevation: Double) -> LocalizedCopy {
        typealias W = FocusConstants.Cost.Wording
        if elevation <= FocusConstants.Cost.elevationSameMax { return W.elevationSame }
        if elevation <= FocusConstants.Cost.elevationSlightMax { return W.elevationSlight }
        return W.elevationMuch
    }

    /// 回落分档：≤ 5 落得快；(5, 10] 一般；> 10 落得慢。
    static func recoveryWording(_ minutes: Double) -> LocalizedCopy {
        typealias W = FocusConstants.Cost.Wording
        if minutes <= FocusConstants.Cost.recoveryFastMax { return W.recoveryFast }
        if minutes <= FocusConstants.Cost.recoveryNormalMax { return W.recoveryNormal }
        return W.recoverySlow
    }

    /// 「字」的口径：字母与数字；标点与空格不算（`CopyBudget.costSentence` 同一数法）。
    static func characterCount(_ sentence: String) -> Int {
        CopyBudget.costSentence.length(of: sentence)
    }
}
