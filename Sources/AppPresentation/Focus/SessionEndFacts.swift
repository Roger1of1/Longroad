import FocusSession
import Foundation

/// What stands behind "See the numbers" on the sheet a focus session ends with, and the time beside its label ("10:02 – 11:47 AM"). Pure: it reads
/// only the ended session's state (`end` and `cost` are both there). The sheet's sentence is not made here (`SessionEndSummary.sentence`); since 25
/// December 2026 (D-UI-28) it says how long the session was and these numbers stand in the closed row, where until then they opened the sheet. 文件只
/// import 纯包（例外 E10 的做法），云端另搭探测包编译、跑它的测试。
///
/// - **读书**：专注了多久（`FocusCost.seatedMinutes`）+ 几段（结束前开始了的读段，`FocusSessionMachine.completedSegments`）；
///   心率与走动后回落只在心率覆盖够时给（覆盖 < 60% 不说，规格 10.5）。
/// - **运动**：心率（同上）+ 这一场多长（起止的整分钟）与怎么结束的（自动收尾 / 到兜底时限 / 本人结束）。
/// - **心率**：高多少取四舍五入的整数（可为负）；说法按引擎的单边分档（`FocusConstants.Cost.elevationSameMax`）：高于界算高，界以内（负数也是）
///   算差不多——没有「偏低」一档，不另定阈值。
/// - **走动后回落**：落在「快」档以内（≤ `FocusConstants.Cost.recoveryFastMax`）写「5 分钟以内」——心率桶 5 分钟一个，更细的分钟数量不出来；
///   「一般」档（≤ `FocusConstants.Cost.recoveryNormalMax`）写四舍五入的分钟数；「慢」档（> 它，引擎同一档）写「向下取整的分钟数以上」——成本计算
///   没观察到回落时取观察窗终点作下界、只在超过这一档的下限时才计（成本计算的注释），所以这一档的数可能是下界（或含下界的均值，只会偏小）。
///  （多段取均值时，含一段下界的均值也可能落回一般档：`FocusCost` 不带哪段是下界，这里不另判。）还没有走动段「No walk yet」，
///   走动段都没走完「Walk not finished」，走完了但还没观察到回落「Too soon to tell」——三种都与成本计算的「不计」规则一致（截断的走动段不算回落）。
public struct SessionEndFacts: Sendable, Equatable {

    /// 一行。
    public enum Item: Sendable, Equatable {
        /// 专注了多久（分钟）与几段。
        case seated(minutes: Int, stretches: Int)
        /// 会话内心率比 HR_base 高多少（bpm，四舍五入，可为负）与按引擎分档的说法。
        case heartRate(deltaBPM: Int, relation: HeartRateRelation)
        /// 走动之后心率回到平常用了多久。
        case afterWalks(AfterWalks)
        /// 运动会话多长（分钟）与怎么结束的。
        case session(minutes: Int, ending: SessionEnding)
    }

    /// 心率与平常比（≤ `elevationSameMax`（含负数）算差不多，高于它算高；没有「偏低」）。
    public enum HeartRateRelation: Sendable, Equatable {
        case above
        case about
    }

    /// 走动后回落的五种说法。
    public enum AfterWalks: Sendable, Equatable {
        /// 回到平常用了多久（分钟）；`isAtMost` 为真时是「minutes 以内」（快档的上限，见类型注释）。只给快档与一般档（都是实测）。
        case recovered(minutes: Int, isAtMost: Bool)
        /// 落得慢（> `FocusConstants.Cost.recoveryNormalMax`）：数可能是下界（没观察到回落时成本计算取观察窗终点），写「minutes 以上」
        ///（向下取整，下界也不会写大）。
        case slow(atLeastMinutes: Int)
        /// 还没有走动段（第一段还没读完就结束了）。
        case noWalkYet
        /// 走动段开始了、一段都没走完（在走动中结束）。
        case walkNotFinished
        /// 走完了，但心率还没观察到回落（观察不足 10 分钟，成本计算不计）。
        case tooSoonToTell
    }

    /// 运动会话怎么结束的（`EndReason`）。
    public enum SessionEnding: Sendable, Equatable {
        /// 识别到运动结束、自动收尾（`.auto`）。
        case onItsOwn
        /// 到兜底时限（`.timeout`）。
        case timeLimit
        /// 本人结束（`.user`）。
        case byYou
    }

    public let kind: FocusKind
    /// 起止（弹层页眉的时刻戳）；`end` 不早于 `start`。
    public let start: Date
    public let end: Date
    /// 从上到下的行；读书 1–3 行、运动 1–2 行。
    public let items: [Item]

    public init(kind: FocusKind, start: Date, end: Date, items: [Item]) {
        self.kind = kind
        self.start = start
        self.end = end
        self.items = items
    }

    /// There is more to show than the length, which the sheet's sentence has said: without a heart rate there is no "See the numbers", and none for a
    /// session of under a minute, which has no sentence either.
    public var hasNumbers: Bool {
        guard end.timeIntervalSince(start) >= 60 else { return false }
        return items.contains { item in
            switch item {
            case .heartRate, .afterWalks: true
            case .seated, .session: false
            }
        }
    }

    /// 结束了且成本已算出的会话 → 这些数字；没结束或没有成本为 nil。
    public static func make(state: FocusSessionState) -> SessionEndFacts? {
        guard let stateEnd = state.end, let cost = state.cost else { return nil }
        let end = max(state.start, stateEnd)
        let heart = heartRate(cost)
        var items: [Item] = []
        switch state.kind {
        case .reading:
            let segments = FocusSessionMachine.completedSegments(state, until: end)
            let stretches = segments.filter { $0.kind == .reading }.count
            items.append(.seated(minutes: max(0, cost.seatedMinutes), stretches: stretches))
            if cost.hasSufficientHRCoverage {
                if let heart { items.append(heart) }
                items.append(.afterWalks(afterWalks(segments: segments, end: end, recoveryMinutes: cost.recoveryMinutes)))
            }
        case .exercise:
            if let heart { items.append(heart) }
            let minutes = Int((end.timeIntervalSince(state.start) / 60).rounded())
            items.append(.session(minutes: max(0, minutes), ending: ending(state.endReason)))
        }
        return SessionEndFacts(kind: state.kind, start: state.start, end: end, items: items)
    }

    /// 心率一格：覆盖不够或没有心率桶为 nil。
    static func heartRate(_ cost: FocusCost) -> Item? {
        guard cost.hasSufficientHRCoverage, let elevation = cost.elevationBPM, elevation.isFinite else { return nil }
        let relation: HeartRateRelation = elevation > FocusConstants.Cost.elevationSameMax ? .above : .about
        return .heartRate(deltaBPM: Int(elevation.rounded()), relation: relation)
    }

    /// 走动后回落（类型注释）：`segments` 是截到结束时刻的实际段，走动段的终点早于结束才算走完（与成本计算同一条）。
    static func afterWalks(segments: [Segment], end: Date, recoveryMinutes: Double?) -> AfterWalks {
        let walks = segments.filter { $0.kind == .walking }
        guard !walks.isEmpty else { return .noWalkYet }
        guard walks.contains(where: { $0.end < end }) else { return .walkNotFinished }
        guard let minutes = recoveryMinutes, minutes.isFinite else { return .tooSoonToTell }
        let fastMax = FocusConstants.Cost.recoveryFastMax
        if minutes <= fastMax {
            return .recovered(minutes: Int(fastMax.rounded()), isAtMost: true)
        }
        if minutes > FocusConstants.Cost.recoveryNormalMax {
            return .slow(atLeastMinutes: Int(minutes.rounded(.down)))
        }
        return .recovered(minutes: Int(minutes.rounded()), isAtMost: false)
    }

    static func ending(_ reason: EndReason?) -> SessionEnding {
        switch reason {
        case .auto: .onItsOwn
        case .timeout: .timeLimit
        case .user, nil: .byYou
        }
    }
}
