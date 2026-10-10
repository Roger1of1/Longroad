import FocusSession
import Foundation

/// 专注结束弹层的事实行与时刻戳（Field Notebook 样稿 focus-and-feeling p5 的 `dl.facts` 与「10:02 – 11:47 AM」；D-UI-10 第 23 条：
/// 事实行是读数，可以出数字）。纯函数，只读结束了的会话状态（`end` 与成本 `cost` 都在）；成本句不在这里重算，弹层的标题仍是
/// `SessionEndSummary.sentence`。文件只 import 纯包（例外 E10 的做法），云端另搭探测包编译、跑它的测试。
///
/// - **读书**：坐了多久（`FocusCost.seatedMinutes`）+ 读了几段（结束前开始了的读段，`FocusSessionMachine.completedSegments`）；
///   心率与走动后回落只在心率覆盖够时给——与成本句同一条（覆盖 < 60% 只说坐了多久，规格 10.5）。
/// - **运动**：心率（同上）+ 这一场多长（起止的整分钟）与怎么结束的（自动收尾 / 到兜底时限 / 本人结束）。
/// - **心率**：高多少取四舍五入的整数（可为负）；说法按引擎的单边分档（`FocusConstants.Cost.elevationSameMax`，与成本句
///   「心率跟平时一样」同一个界）：高于界算高，界以内（负数也是）算差不多——没有「偏低」一档，不另定阈值，标题与这一格不会打架。
/// - **走动后回落**：落在「快」档以内（≤ `FocusConstants.Cost.recoveryFastMax`）写「≤ 5」——心率桶 5 分钟一个，更细的分钟数量不出来
///  （样稿也这么写）；「一般」档（≤ `FocusConstants.Cost.recoveryNormalMax`）写四舍五入的分钟数、说回到平时；「慢」档（> 它，引擎同一档）
///   写「≥ 向下取整的分钟数」、说落得慢——成本计算没观察到回落时取观察窗终点作下界、只在超过这一档的下限时才计（成本计算的注释），
///   所以这一档的数可能是下界（或含下界的均值，只会偏小），「≥」与「落得慢」两种情况都成立，不说回到平时。（多段取均值时，含一段下界的
///   均值也可能落回一般档：`FocusCost` 不带哪段是下界，成本句同样说「一般」，这里不另判。）还没有走动段「no walk yet」，
///   走动段都没走完「walk not finished」，走完了但还没观察到回落「too soon to tell」——三种都与成本计算的「不计」规则一致（截断的走动段不算回落）。
public struct SessionEndFacts: Sendable, Equatable {

    /// 事实行的一格。
    public enum Item: Sendable, Equatable {
        /// 坐了多久（分钟）与读了几段。
        case seated(minutes: Int, stretches: Int)
        /// 会话内心率比 HR_base 高多少（bpm，四舍五入，可为负）与按引擎分档的说法。
        case heartRate(deltaBPM: Int, relation: HeartRateRelation)
        /// 走动之后心率回到平常用了多久。
        case afterWalks(AfterWalks)
        /// 运动会话多长（分钟）与怎么结束的。
        case session(minutes: Int, ending: SessionEnding)
    }

    /// 心率与平常比（分档同成本句：≤ `elevationSameMax`（含负数）算差不多，高于它算高；没有「偏低」）。
    public enum HeartRateRelation: Sendable, Equatable {
        case above
        case about
    }

    /// 走动后回落的五种说法。
    public enum AfterWalks: Sendable, Equatable {
        /// 回到平常用了多久（分钟）；`isAtMost` 为真时是「≤ minutes」（快档的上限，见类型注释）。只给快档与一般档（都是实测）。
        case recovered(minutes: Int, isAtMost: Bool)
        /// 落得慢（> `FocusConstants.Cost.recoveryNormalMax`）：数可能是下界（没观察到回落时成本计算取观察窗终点），写「≥ minutes」
        ///（向下取整，下界也不会写大）、不说回到平时。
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
    /// 从左到右的格；读书 1–3 格、运动 1–2 格。
    public let items: [Item]

    public init(kind: FocusKind, start: Date, end: Date, items: [Item]) {
        self.kind = kind
        self.start = start
        self.end = end
        self.items = items
    }

    /// 结束了且成本已算出的会话 → 事实行；没结束或没有成本为 nil。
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
