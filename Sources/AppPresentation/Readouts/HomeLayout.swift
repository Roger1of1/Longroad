import FocusSession
import Foundation

/// 首页此刻画哪些读数条目、哪颗主按钮（D-UI-10 第 3、11 条；批评 C18、G1、G2）。纯函数，表驱动测试逐格查。
///
/// - **条目**：坡度、天气、今天的路、身体年龄（this order since 23 October 2026: Roger asked for Home to lead with the one-line
///   verdict under the picture, slope and weather as one compact line each (`Entry.isCompact`), and the weekly, veiled body age
///   at the bottom）。身体年龄：关闭身体年龄（`bodyAgeOptOut`）或「首页隐藏年龄行」（`hidesAgeLine`）时没有这一条
///  （第 3 条；首页没有这一条，便没有进身体年龄详情页的入口）。
/// - **会话中**（C18，样稿）：读书时会话条目顶替坡度与身体年龄（剩天气、今天的路）；走动段只剩天气（「今天的路」由会话条目里的走动线代替）；
///   运动时剩天气与今天的路。
/// - **权益**：放行时照常；未判定的那几秒（R-P6-23）条目照排、一律按「还没有」画、不出数也不出按钮；锁定（第 11 条，R-P5-B6）只画线稿与锁定卡，
///   没有条目与操作行——进行中的会话照常显示会话条目与「End focus」（R-P6-9）。
public enum HomeLayout {

    public enum Entry: String, Sendable, Equatable, CaseIterable {
        case slope
        case weather
        case bodyAge
        case road

        /// Drawn on Home as one compact line (icon, sentence, number, chevron) rather than a full four-part entry: slope and
        /// weather, the two readouts that explain the picture right above them (23 October 2026). Today's road and body age keep
        /// the full entry (the road's micro mark is its point; body age keeps its veil and "Tap to show"). The detail pages are
        /// the same for both kinds.
        public var isCompact: Bool {
            switch self {
            case .slope, .weather: true
            case .bodyAge, .road: false
            }
        }
    }

    public enum Access: Sendable, Equatable {
        case open
        case pendingEntitlement
        case locked
    }

    /// 会话此刻在哪一段（`FocusPhase` 去掉段的细节；已结束与没有会话都是 `.idle`）。
    public enum SessionStage: String, Sendable, Equatable, CaseIterable {
        case idle
        case reading
        case walking
        case exercising
    }

    /// 主按钮：空闲时「Start focus」，会话中原地变「End focus」（A1）。
    public enum Primary: String, Sendable, Equatable {
        case startFocus
        case endFocus
    }

    public struct Layout: Sendable, Equatable {
        public let entries: [Entry]
        /// 条目出数（否则一律按「还没有」画，不出数、不出时刻）。
        public let showsValues: Bool
        public let showsSessionEntry: Bool
        public let primary: Primary?
        /// 「How do you feel?」。
        public let showsCheckIn: Bool

        public init(entries: [Entry], showsValues: Bool, showsSessionEntry: Bool, primary: Primary?, showsCheckIn: Bool) {
            self.entries = entries
            self.showsValues = showsValues
            self.showsSessionEntry = showsSessionEntry
            self.primary = primary
            self.showsCheckIn = showsCheckIn
        }
    }

    public static func stage(of phase: FocusPhase?) -> SessionStage {
        switch phase {
        case .reading?: .reading
        case .walking?: .walking
        case .exercising?: .exercising
        case .ended?, nil: .idle
        }
    }

    /// 首页有没有身体年龄这一条（第 3 条）。
    public static func showsBodyAge(bodyAgeOptOut: Bool, hidesAgeLine: Bool) -> Bool {
        !bodyAgeOptOut && !hidesAgeLine
    }

    /// 点开这一条进的是不是首跑页（A11；批评 C7）：只在首跑（还没有已结算的快照）且这一页自己的读数还在等时。坡度首跑时一定在等
    ///（`SlopeReadout.Wait.firstData`）；天气看画的那张未结算快照——今晨有主睡眠时照样有预报（T36），有预报就开天气页；身体年龄有早期
    /// 估计或正式值（回填完、第一次结算前就会重算周更）就开身体年龄页；今天的路首跑时照样有步数，从不换。详情页因此与首页条目同源。
    public static func opensFirstRunPage(
        _ entry: Entry, firstRun: Bool, slope: SlopeReadout.State, weather: WeatherReadout.State, bodyAge: BodyAgeFigures.State?
    ) -> Bool {
        guard firstRun else { return false }
        switch entry {
        case .slope:
            if case .reading = slope { return false }
            return true
        case .weather:
            if case .forecast = weather { return false }
            return true
        case .bodyAge:
            switch bodyAge {
            case .released?, .early?: return false
            case .calibrating?, nil: return true
            }
        case .road:
            return false
        }
    }

    public static func layout(access: Access, stage: SessionStage, bodyAgeOptOut: Bool, hidesAgeLine: Bool) -> Layout {
        let inSession = stage != .idle
        switch access {
        case .locked:
            return Layout(entries: [], showsValues: false, showsSessionEntry: inSession, primary: inSession ? .endFocus : nil, showsCheckIn: false)
        case .pendingEntitlement:
            return Layout(
                entries: entries(stage: .idle, bodyAgeOptOut: bodyAgeOptOut, hidesAgeLine: hidesAgeLine),
                showsValues: false, showsSessionEntry: false, primary: nil, showsCheckIn: false
            )
        case .open:
            return Layout(
                entries: entries(stage: stage, bodyAgeOptOut: bodyAgeOptOut, hidesAgeLine: hidesAgeLine),
                showsValues: true, showsSessionEntry: inSession, primary: inSession ? .endFocus : .startFocus, showsCheckIn: true
            )
        }
    }

    static func entries(stage: SessionStage, bodyAgeOptOut: Bool, hidesAgeLine: Bool) -> [Entry] {
        let bodyAge = showsBodyAge(bodyAgeOptOut: bodyAgeOptOut, hidesAgeLine: hidesAgeLine)
        switch stage {
        case .idle: return bodyAge ? [.slope, .weather, .road, .bodyAge] : [.slope, .weather, .road]
        case .reading, .exercising: return [.weather, .road]
        case .walking: return [.weather]
        }
    }
}
