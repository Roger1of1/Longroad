import FocusSession
import Foundation
import SceneEngine

/// 首页此刻画哪些读数条目、哪颗主按钮（D-UI-10 第 3、11 条；批评 C18、G1、G2）。纯函数，表驱动测试逐格查。
///
/// - **条目**：坡度、天气、精力 (Energy, LP4 Step C, after the weather and only while idle, like the slope)、today's age (the daily
///   age's phase 2, after the energy, idle only, gone while body age is off)、今天的路、身体年龄（this order since 23 October 2026: Roger asked for Home to lead with the one-line
///   verdict under the picture, and the weekly body age at the bottom; since D-UI-14 all four are full entries in the
///   Notes section）。身体年龄：关闭身体年龄（`bodyAgeOptOut`）或「首页隐藏年龄行」（`hidesAgeLine`）时没有这一条
///  （第 3 条；首页没有这一条，便没有进身体年龄详情页的入口）。
/// - **会话中**（C18，样稿）：读书时会话条目顶替坡度与身体年龄（剩天气、今天的路）；走动段只剩天气（「今天的路」由会话条目里的走动线代替）；
///   运动时剩天气与今天的路。
/// - **权益**：放行时照常；未判定的那几秒（R-P6-23）条目照排、一律按「还没有」画、不出数也不出按钮（and Notes is not offered, below）；锁定（第 11 条，R-P5-B6）只画线稿与锁定卡，
///   没有条目与操作行——进行中的会话照常显示会话条目与「End focus」（R-P6-9）。
/// - **Two layers** (D-UI-14, 26 October 2026): Home shows the verdict, one summary line (`showsSummary`, `HomeSummary`) and the
///   two actions; the entries live in the "Notes" section one tap deeper (`showsNotes`: the toggle and, when it is open, the
///   entries). Both only while the entitlement admits readouts: while it is pending there is nothing true to sum up and nothing
///   to unfold, so Home shows the picture alone until it is decided.
public enum HomeLayout {

    public enum Entry: String, Sendable, Equatable, CaseIterable {
        case slope
        case weather
        case bodyAge
        case road
        /// The figure's energy now (LP4 Step C, 10 November 2026; LP4-D7): after the weather, idle only (`SpiritReadout`).
        case energy
        /// Today's age (the daily age's phase 2, 11 November 2026): after the energy, idle only, and not while body age is off
        /// (one switch, spec §6.4: the age framing goes with it) (`FigureAgeReadout`).
        case figureAge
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

    /// 主按钮：空闲时 "Focus 40 min"（`Layout.focusMinutes`），会话中原地变「End focus」（A1）。
    public enum Primary: String, Sendable, Equatable {
        case startFocus
        case endFocus
    }

    public struct Layout: Sendable, Equatable {
        /// The entries in the "Notes" section (drawn only while `showsNotes` and the section is open).
        public let entries: [Entry]
        /// What Details has a card for (the Notebook's "Today"): the entries of a day without a session, whatever stage one is in. The
        /// picture opens every page during a session too, and Details is where somebody goes to look things up.
        public let cards: [Entry]
        /// 条目出数（否则一律按「还没有」画，不出数、不出时刻）。
        public let showsValues: Bool
        public let showsSessionEntry: Bool
        public let primary: Primary?
        /// The minutes the button names while it starts a session ("Focus 40 min", D-UI-25; `FocusPort.focusMinutes`); nil: it says
        /// "Start focus" (a workout is recognised, or the minutes are not read yet), and always nil when it is not there to start one.
        public let focusMinutes: Int?
        /// 「How do you feel?」。
        public let showsCheckIn: Bool
        /// The summary line under the verdict (drawn when `HomeSummary` has something to say).
        public let showsSummary: Bool
        /// The "Notes" toggle, and the entries under it when it is open.
        public let showsNotes: Bool
        /// The parts of the scene Home's picture whose page a touch opens (D-UI-29, 25 December 2026; `ScenePart.page`): the person not
        /// while body age is off, as their entry. A session changes nothing here.
        public let parts: [ScenePart]

        public init(
            entries: [Entry], cards: [Entry], showsValues: Bool, showsSessionEntry: Bool, primary: Primary?, focusMinutes: Int? = nil,
            showsCheckIn: Bool, showsSummary: Bool, showsNotes: Bool, parts: [ScenePart] = []
        ) {
            self.entries = entries
            self.cards = cards
            self.showsValues = showsValues
            self.showsSessionEntry = showsSessionEntry
            self.primary = primary
            self.focusMinutes = primary == .startFocus ? focusMinutes : nil
            self.showsCheckIn = showsCheckIn
            self.showsSummary = showsSummary
            self.showsNotes = showsNotes
            self.parts = parts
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
    ///（`SlopeReadout.Wait.firstData`）；天气看画的那张未结算快照——今晨有主睡眠时照样有预报（T36），有预报就开天气页；今天的路首跑时照样
    /// 有步数，从不换。详情页因此与首页条目同源。Body age opens its own page as soon as it has something of its own to say, a
    /// number or what it waits for (25 December 2026, D-UI-25); only while nothing is read yet the first-run page stands in for it,
    /// which shows the history coming in.
    public static func opensFirstRunPage(
        _ entry: Entry, firstRun: Bool, slope: SlopeReadout.State, weather: WeatherReadout.State, bodyAge: BodyAgeFigures.State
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
            return bodyAge == .waiting(.notRead)
        case .road, .energy, .figureAge:
            return false
        }
    }

    /// `focusMinutes`: what the focus button may name (`SceneScreenModel.focusMinutes`).
    public static func layout(
        access: Access, stage: SessionStage, bodyAgeOptOut: Bool, hidesAgeLine: Bool, focusMinutes: Int? = nil
    ) -> Layout {
        let inSession = stage != .idle
        let cards: [Entry] = entries(stage: .idle, bodyAgeOptOut: bodyAgeOptOut, hidesAgeLine: hidesAgeLine)
        switch access {
        case .locked:
            return Layout(
                entries: [], cards: [], showsValues: false, showsSessionEntry: inSession, primary: inSession ? .endFocus : nil,
                showsCheckIn: false, showsSummary: false, showsNotes: false
            )
        case .pendingEntitlement:
            return Layout(
                entries: cards, cards: cards, showsValues: false, showsSessionEntry: false, primary: nil, showsCheckIn: false,
                showsSummary: false, showsNotes: false
            )
        case .open:
            let entries = entries(stage: stage, bodyAgeOptOut: bodyAgeOptOut, hidesAgeLine: hidesAgeLine)
            return Layout(
                entries: entries, cards: cards, showsValues: true, showsSessionEntry: inSession, primary: inSession ? .endFocus : .startFocus,
                focusMinutes: focusMinutes, showsCheckIn: true, showsSummary: true, showsNotes: !entries.isEmpty,
                parts: ScenePart.allCases.filter { $0 != .you || !bodyAgeOptOut }
            )
        }
    }

    static func entries(stage: SessionStage, bodyAgeOptOut: Bool, hidesAgeLine: Bool) -> [Entry] {
        let bodyAge = showsBodyAge(bodyAgeOptOut: bodyAgeOptOut, hidesAgeLine: hidesAgeLine)
        switch stage {
        case .idle:
            var idle: [Entry] = bodyAgeOptOut ? [.slope, .weather, .energy, .road] : [.slope, .weather, .energy, .figureAge, .road]
            if bodyAge { idle.append(.bodyAge) }
            return idle
        case .reading, .exercising: return [.weather, .road]
        case .walking: return [.weather]
        }
    }
}
