import AppPresentation
import Insights
import SceneEngine
import SwiftUI

/// 首页读数此刻的值（`SceneScreenContent` 按时刻从场景屏模型与首页读数模型现取，视图只排版；D-UI-8、D-UI-10 第 3–9 条）。
struct HomeReadouts {
    let slope: SlopeReadout.State
    /// 这一档从哪天起（「since Oct 3」；坡度详情页的记录时刻）。
    let slopeSince: Date?
    let weather: WeatherReadout.State
    /// 身体年龄；还没读、关闭或不能出数为 nil。
    let bodyAge: BodyAgeFigures.State?
    let road: RoadReadout.State
    /// 画面那张快照写下的时刻（今天的路的「记录时刻」）；没有画为 nil。
    let stamp: Date?
    /// 还没有已结算的快照（首跑）。
    let firstRun: Bool
    /// 首页读数模型读过一次（`HomeReadoutsModel.isLoaded`）。之前快照与报告都还没读回来，各条按「还没有」画（同 R-P6-23），
    /// 不先说首跑或「昨晚还没进来」。
    let isLoaded: Bool
    let now: Date
}

/// 首页的读数条目（样稿 `ul.entries`）：固定顺序坡度、天气、今天的路、身体年龄（哪几条由 `HomeLayout` 定），上面一条印刷横线，
/// 每条自己画下面那条。Since 23 October 2026 slope and weather are one compact line each (`CompactEntry`; `HomeLayout.Entry.isCompact`)
/// and body age comes last, still veiled; today's road and body age keep the full four-part entry. 权益未判定的那几秒（R-P6-23）
/// 与首页读数还没读过一次时，一律按「还没有」画、点了不开（`showsValues == false`）。
struct HomeEntries: View {
    let entries: [HomeLayout.Entry]
    let showsValues: Bool
    let readouts: HomeReadouts
    /// 身体年龄此刻显出（每次进入首页默认遮住，D-UI-10 第 3 条）。
    let bodyAgeRevealed: Bool
    let onRevealBodyAge: () -> Void
    let onOpen: (HomeLayout.Entry) -> Void
    /// 第一条上面那条横线；紧跟在会话条目下面时不画（会话条目自己画了下面那条，样稿 `.session~.entries`）。
    var showsTopRule: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            if showsTopRule {
                NotebookRule()
            }
            ForEach(entries, id: \.self) { entry in
                row(entry)
            }
        }
    }

    @ViewBuilder
    private func row(_ entry: HomeLayout.Entry) -> some View {
        if showsValues {
            switch entry {
            case .slope:
                CompactSlopeEntry(state: readouts.slope) { onOpen(.slope) }
            case .weather:
                CompactWeatherEntry(readouts: readouts) { onOpen(.weather) }
            case .bodyAge:
                BodyAgeEntry(state: readouts.bodyAge, revealed: bodyAgeRevealed, onReveal: onRevealBodyAge) { onOpen(.bodyAge) }
            case .road:
                RoadEntry(state: readouts.road, stamp: readouts.stamp) { onOpen(.road) }
            }
        } else if entry.isCompact {
            CompactNotYetEntry(entry: entry)
        } else {
            NotYetEntry(entry: entry)
        }
    }
}

extension HomeLayout.Entry {
    /// 条目的标签（小型大写；compact entries do not print it, VoiceOver reads it before the sentence）。
    var labelKey: LocalizedStringKey {
        switch self {
        case .slope: "home.entry.slope.label"
        case .weather: "home.entry.weather.label"
        case .bodyAge: "home.entry.bodyAge.label"
        case .road: "home.entry.road.label"
        }
    }

    /// 页边图标（天气条目另按此刻的天气换，见 `CompactWeatherEntry`）。
    var mark: NotebookMark {
        switch self {
        case .slope: .slope
        case .weather: .pending
        case .bodyAge: .bodyAge
        case .road: .todaysRoad
        }
    }

    /// 条目整行按钮的标识（`scene.entry.<key>`）。
    var identifier: String {
        AccessibilityID.Scene.entry(rawValue)
    }
}

/// 权益未判定的那几秒、首页读数还没读过一次时：同样四部分，句子「Not yet」，数值「—」，点了不开——整行按钮禁用（R-P6-23）：
/// 读屏读「dimmed」、不当可操作的按钮，按下也不垫底色；样子不变（`NotebookRowButtonStyle` 不看 `isEnabled`，这一行本来就是
/// 「还没有」的墨色）。
private struct NotYetEntry: View {
    let entry: HomeLayout.Entry

    var body: some View {
        ReadoutEntry(
            mark: entry.mark, label: Text(entry.labelKey), title: Text("home.entry.pending"), isPending: true,
            identifier: entry.identifier, action: {}
        ) {
            ReadoutMeasure(value: ReadoutValue.pending) {
                PendingMicroMark()
            }
        }
        .disabled(true)
    }
}

// MARK: - 身体年龄

/// 身体年龄（样稿 body 条目；A4、A10，D-UI-10 第 3、4、7 条）：有数（正式值或早期估计）时默认遮住，「Tap to show」原地显出；
/// 显出后是点（岁）、区间刻度（带参照的实际年龄）与「range 35–39」，标题按呈现类别。校准中还没有数：说「Calibrating」。
private struct BodyAgeEntry: View {
    let state: BodyAgeFigures.State?
    let revealed: Bool
    let onReveal: () -> Void
    let action: () -> Void

    @Environment(\.calendar) private var calendar

    var body: some View {
        switch state {
        case .released(let figures)?:
            figuresEntry(figures, isEarly: false)
        case .early(let estimate)?:
            figuresEntry(estimate.figures, isEarly: true)
        case .calibrating?:
            ReadoutEntry(
                pendingMark: .bodyAge, label: Text(HomeLayout.Entry.bodyAge.labelKey), title: Text("home.bodyAge.calibrating"),
                context: Text("home.bodyAge.calibrating.context"), identifier: HomeLayout.Entry.bodyAge.identifier, action: action
            )
        case nil:
            ReadoutEntry(
                pendingMark: .bodyAge, label: Text(HomeLayout.Entry.bodyAge.labelKey), title: Text("home.entry.pending"),
                context: Text("home.bodyAge.updatesMondays"), identifier: HomeLayout.Entry.bodyAge.identifier, action: action
            )
        }
    }

    @ViewBuilder
    private func figuresEntry(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        if revealed {
            ReadoutEntry(
                mark: .bodyAge, label: Text(HomeLayout.Entry.bodyAge.labelKey), stamp: stamp(figures),
                title: ReadoutText.bodyAgeTitle(figures), confidence: earlyMarks(isEarly),
                identifier: HomeLayout.Entry.bodyAge.identifier, action: action
            ) {
                BodyAgeMeasure(figures: figures, isEarly: isEarly)
            }
        } else {
            ReadoutEntry(
                mark: .bodyAge, label: Text(HomeLayout.Entry.bodyAge.labelKey), stamp: stamp(figures), title: Text("home.bodyAge.hidden"),
                confidence: earlyMarks(isEarly), identifier: HomeLayout.Entry.bodyAge.identifier, measureIsInteractive: true,
                action: action
            ) {
                BodyAgeVeil(onReveal: onReveal)
            }
        }
    }

    /// 周更的那个星期一（「Mon, Oct 6」）。
    private func stamp(_ figures: BodyAgeFigures) -> Text? {
        WeekIndexDate.mondayStart(ofWeek: figures.weekIndex, calendar: calendar).map(ReadoutText.weekdayDay)
    }

    /// 早期估计：眉行画置信刻痕一道并写出「Early estimate」（A10；D-UI-10 第 5 条；规格 6.4「标 Early estimate」），遮住与显出都写
    ///（只是一个词，不露年龄）。坡度的眉行只画刻痕。
    private func earlyMarks(_ isEarly: Bool) -> ConfidenceMarks? {
        isEarly ? ConfidenceMarks(marks: ConfidenceTally.earlyEstimate, words: Text("home.confidence.early")) : nil
    }
}

/// 遮住的量值行：斜线遮罩 + 「Tap to show」（`scene.bodyAgeReveal`，单独可点、单独可读）+「updates Mondays」。
private struct BodyAgeVeil: View {
    let onReveal: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            HatchedVeilRevealButton(title: Text("home.bodyAge.reveal"), spokenLabel: Text("home.bodyAge.reveal.a11y"), action: onReveal)
                .accessibilityIdentifier(AccessibilityID.Scene.bodyAgeReveal)
            Text("home.bodyAge.updatesMondays")
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 显出的量值行：点（岁；不知道生日时写 Δ）、区间刻度（参照 = 实际年龄）、区间（早期估计说「early estimate」）。年龄数字
/// `privacySensitive`（与灰盒的年龄行、组件的年龄行同一口径，规格 10.2）。
private struct BodyAgeMeasure: View {
    let figures: BodyAgeFigures
    let isEarly: Bool

    var body: some View {
        ReadoutMeasure(value: value, context: context) {
            if let domain {
                RangeMicroMark(domain: domain, band: band, value: point, reference: reference)
            } else {
                PendingMicroMark()
            }
        }
        .privacySensitive()
    }

    private var point: Double {
        Double(figures.point ?? figures.delta)
    }

    private var band: ClosedRange<Double> {
        let range: ClosedRange<Int> = figures.likelyRange ?? figures.deltaRange
        return Double(range.lowerBound)...Double(range.upperBound)
    }

    private var reference: Double? {
        figures.actualAge.map(Double.init)
    }

    private var domain: ClosedRange<Double>? {
        MicroMarkDomain.range(band: band, value: point, reference: reference ?? (figures.point == nil ? 0 : nil))
    }

    private var value: ReadoutValue {
        if let point = figures.point {
            return ReadoutValue(Text(point, format: .number), unit: Text("home.unit.years"))
        }
        return ReadoutValue(Text(figures.delta, format: .number.sign(strategy: .always())), unit: Text("home.unit.years"))
    }

    private var context: Text {
        let range: ClosedRange<Int> = figures.likelyRange ?? figures.deltaRange
        if isEarly {
            return Text("home.bodyAge.earlyRange \(range.lowerBound) \(range.upperBound)")
        }
        return Text("home.bodyAge.range \(range.lowerBound) \(range.upperBound)")
    }
}

// MARK: - 今天的路

/// 今天的路（样稿 road 条目；D-UI-10 第 8 条）：「62% of today's road」、今天的步数、路的刻度、昨晚睡了多久。
private struct RoadEntry: View {
    let state: RoadReadout.State
    let stamp: Date?
    let action: () -> Void

    var body: some View {
        switch state {
        case .reading(let readout):
            ReadoutEntry(
                mark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: stamp.map(ReadoutText.time),
                title: Text("home.road.title \(readout.percent)"), identifier: HomeLayout.Entry.road.identifier, action: action
            ) {
                ReadoutMeasure(value: Self.value(readout.steps), context: Self.context(readout.context)) {
                    RoadMicroMark(position: readout.position)
                }
            }
        case .waiting:
            ReadoutEntry(
                pendingMark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: Text("home.stamp.notYet"),
                title: Text("home.road.wait"), context: Text("home.road.wait.context"), identifier: HomeLayout.Entry.road.identifier,
                action: action
            )
        }
    }

    static func value(_ steps: Int?) -> ReadoutValue {
        guard let steps else { return ReadoutValue.pending }
        return ReadoutValue(Text(steps, format: .number), unit: Text("home.unit.steps"))
    }

    static func context(_ context: RoadReadout.Context) -> Text {
        switch context {
        case .slept(let hours):
            guard let parts = DurationParts.make(hours: hours) else { return Text("home.road.sleepNotIn") }
            return Text("home.road.slept \(ReadoutText.duration(parts))")
        case .stepsOnly:
            return Text("home.road.stepsOnly")
        case .sleepNotIn:
            return Text("home.road.sleepNotIn")
        }
    }
}
