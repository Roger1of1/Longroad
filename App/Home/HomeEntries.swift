import AppPresentation
import Insights
import SceneEngine
import SwiftUI
import VitalsCore

/// 首页读数此刻的值（`SceneScreenContent` 按时刻从场景屏模型与首页读数模型现取，视图只排版；D-UI-8、D-UI-10 第 3–9 条）。
struct HomeReadouts {
    let slope: SlopeReadout.State
    /// 这一档从哪天起（「since Oct 3」；坡度详情页的记录时刻）。
    let slopeSince: Date?
    let weather: WeatherReadout.State
    /// The figure's energy now (LP4 Step C): the reading the picture draws.
    let energy: SpiritReadout.State
    /// Today's age (the daily age's phase 2): the age the picture draws and the morning record's reason.
    let figureAge: FigureAgeReadout.State
    /// The last nights' recovery (per cent off the usual) and last night's sleep beside the usual, today's advice and what it was made
    /// from: what the pages set their first words against (`RecoveryPage`, `YouPage`, `StepsPage`). Each nil where it is not known.
    let recoveryPercent: Int?
    /// Last night's time asleep (Details' card "Last night"), and the same beside the usual; the second needs both.
    let slept: DurationParts?
    let sleep: SleepAgainstUsual?
    let action: ActionLineFact?
    /// What Home's sentence asks for now (`SceneParameters.advice`), and whether it is yesterday's walk that it keeps up. The pages' own
    /// advice stands back where the day asks for something else (`call(calendar:)`).
    let advice: DayAdvice?
    let walkIsKeptUp: Bool
    let typicalSteps: Double?
    let actualAge: Int?
    /// Body age: a number, an early number, or what it waits for (`.notRead` while it is turned off: then nothing draws it).
    let bodyAge: BodyAgeFigures.State
    let road: RoadReadout.State
    /// 画面那张快照写下的时刻（今天的路的「记录时刻」）；没有画为 nil。
    let stamp: Date?
    /// 还没有已结算的快照（首跑）。
    let firstRun: Bool
    /// 首页读数模型读过一次（`HomeReadoutsModel.isLoaded`）。之前快照与报告都还没读回来，各条按「还没有」画（同 R-P6-23），
    /// 不先说首跑或「昨晚还没进来」。
    let isLoaded: Bool
    let now: Date

    /// What the day asks for, against what a page would say by itself: Home's advice wins on every page (`DayCall`).
    func call(calendar: Calendar) -> DayCall {
        DayCall.make(advice: advice, action: action, person: figureAge, slope: slope, at: now, calendar: calendar)
    }
}

/// 首页的读数条目（样稿 `ul.entries`）：固定顺序坡度、天气、今天的路、身体年龄（哪几条由 `HomeLayout` 定），每条自己画下面那条横线。
/// Since D-UI-14 (26 October 2026, mock D) they live in Home's "Notes" section, one tap under the summary line,
/// and all four are full notebook entries again (label and record time, sentence, value with its micro mark, chevron); tapping
/// one opens its detail sheet as before. At most two pencil notes (English only, `ReadoutMeasure`'s `note`): "Your usual" by the
/// slope's range and "Then medium energy" by the weather strip. 权益未判定的那几秒（R-P6-23）与首页读数还没读过一次时，一律按「还没有」画、
/// 点了不开（`showsValues == false`）。
///
/// D-UI-15 as revised (27 October 2026; Roger: the entries must not be joined, and the icons go on white): each entry is a paper
/// piece of its own (`HomeLayout.Entry.pieceSeed`), wide enough to hold its margin icon, between the same edges as Home's other
/// pieces and with the same gaps (`NotebookMetrics`); no printed rules between them.
struct HomeEntries: View {
    let entries: [HomeLayout.Entry]
    let showsValues: Bool
    let readouts: HomeReadouts
    let onOpen: (HomeLayout.Entry) -> Void
    /// VoiceOver focus on the first entry (`HomeBody` moves it there when the section opens from the toggle).
    let firstEntryFocus: AccessibilityFocusState<Bool>.Binding
    /// The rows have been told to arrive, one after another (`paperRow`); true: they are simply there (the example).
    var rowsArrived: Bool = true
    /// The rows are on the page and may arrive.
    var onRowsAppeared: () -> Void = {}

    var body: some View {
        VStack(spacing: NotebookMetrics.pieceSpacing) {
            ForEach(entries.indices, id: \.self) { index in
                if index == 0 {
                    row(entries[index])
                        .accessibilityFocused(firstEntryFocus)
                        .paperRow(index, arrived: rowsArrived)
                } else {
                    row(entries[index])
                        .paperRow(index, arrived: rowsArrived)
                }
            }
        }
        .onAppear(perform: onRowsAppeared)
    }

    @ViewBuilder
    private func row(_ entry: HomeLayout.Entry) -> some View {
        if showsValues {
            switch entry {
            case .slope:
                SlopeEntry(state: readouts.slope, since: readouts.slopeSince, stamp: readouts.stamp) { onOpen(.slope) }
            case .weather:
                WeatherEntry(readouts: readouts) { onOpen(.weather) }
            case .bodyAge:
                BodyAgeEntry(state: readouts.bodyAge) { onOpen(.bodyAge) }
            case .road:
                RoadEntry(state: readouts.road, stamp: readouts.stamp) { onOpen(.road) }
            case .energy:
                EnergyEntry(state: readouts.energy, now: readouts.now) { onOpen(.energy) }
            case .figureAge:
                FigureAgeEntry(state: readouts.figureAge) { onOpen(.figureAge) }
            }
        } else {
            NotYetEntry(entry: entry)
        }
    }
}

extension HomeLayout.Entry {
    /// 条目的标签（小型大写）。
    var labelKey: LocalizedStringKey {
        switch self {
        case .slope: "home.entry.slope.label"
        case .weather: "home.entry.weather.label"
        case .bodyAge: "home.entry.bodyAge.label"
        case .road: "home.entry.road.label"
        case .energy: "home.entry.energy.label"
        case .figureAge: "home.entry.figureAge.label"
        }
    }

    /// 页边图标（天气条目另按此刻的天气换，见 `WeatherEntry`）。
    var mark: NotebookMark {
        switch self {
        case .slope: .slope
        case .weather: .pending
        case .bodyAge: .heart
        case .road: .todaysRoad
        case .energy: .checkIn
        case .figureAge: .person
        }
    }

    /// 条目整行按钮的标识（`scene.entry.<key>`）。
    var identifier: String {
        AccessibilityID.Scene.entry(rawValue)
    }

    /// The entry's paper piece on Home (D-UI-15): a constant per entry, so each keeps its piece whichever entries are shown.
    var pieceSeed: Int {
        switch self {
        case .slope: 7
        case .weather: 8
        case .road: 9
        case .bodyAge: 10
        case .energy: 11
        case .figureAge: 12
        }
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
            identifier: entry.identifier, pieceSeed: entry.pieceSeed, action: {}
        ) {
            ReadoutMeasure(value: ReadoutValue.pending) {
                PendingMicroMark()
            }
        }
        .disabled(true)
    }
}

// MARK: - 坡度

/// Recovery (the mock's slope entry): since when, the week's recovery in a word, the 7-night average (ms), and the usual range's band
/// with the dot (pencil note "Your usual"). While it waits it says for what.
private struct SlopeEntry: View {
    let state: SlopeReadout.State
    let since: Date?
    let stamp: Date?
    let action: () -> Void

    var body: some View {
        switch state {
        case .reading(let readout):
            let domain: ClosedRange<Double>? = MicroMarkDomain.range(band: readout.usualRange, value: readout.milliseconds)
            ReadoutEntry(
                mark: .slope, label: Text(HomeLayout.Entry.slope.labelKey), stamp: sinceText, title: Text(ReadoutText.recoveryWord(readout.tier)),
                identifier: HomeLayout.Entry.slope.identifier,
                pieceSeed: HomeLayout.Entry.slope.pieceSeed, action: action
            ) {
                ReadoutMeasure(value: Self.value(readout), note: Self.usualNote(readout, domain: domain)) {
                    rangeMark(readout, domain: domain)
                }
            }
        case .waiting(let wait):
            ReadoutEntry(
                mark: .slope, label: Text(HomeLayout.Entry.slope.labelKey), stamp: waitStamp(wait), title: Text(ReadoutText.slopeWaitTitle(wait)),
                isPending: true, identifier: HomeLayout.Entry.slope.identifier, pieceSeed: HomeLayout.Entry.slope.pieceSeed, action: action
            ) {
                ReadoutMeasure(value: ReadoutValue.pending, context: Self.waitContext(wait)) {
                    PendingMicroMark()
                }
            }
        }
    }

    /// The usual range's band with the 7-night average on it (`domain`: the mark's scale, nil when there is nothing to draw).
    @ViewBuilder
    private func rangeMark(_ readout: SlopeReadout, domain: ClosedRange<Double>?) -> some View {
        if let domain {
            RangeMicroMark(domain: domain, band: readout.usualRange, value: readout.milliseconds)
        } else {
            PendingMicroMark()
        }
    }

    /// The pencil note "Your usual" by the range mark, when the mark draws a usual range.
    private static func usualNote(_ readout: SlopeReadout, domain: ClosedRange<Double>?) -> Text? {
        guard domain != nil, readout.usualRange != nil else { return nil }
        return Text("home.note.usual")
    }

    /// 「Since Mon, Oct 19」：这一档从哪天起。
    private var sinceText: Text? {
        since.map { date in Text("home.slope.since \(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())") }
    }

    /// 首跑写「Not yet」，其余写画面那张快照的时刻。
    private func waitStamp(_ wait: SlopeReadout.Wait) -> Text {
        if case .firstData = wait { return Text("home.stamp.notYet") }
        return stamp.map(ReadoutText.time) ?? Text("home.stamp.notYet")
    }

    /// Why the slope is not assessed today, when that is the reason (the other waits say it in the sentence).
    private static func waitContext(_ wait: SlopeReadout.Wait) -> Text? {
        guard wait.kind == .noReading, case .notAssessed(let reason) = wait else { return nil }
        return Text(ReadoutText.hazeReason(reason))
    }

    /// 「46 ms」；还没有 7 夜均值：「—」。
    static func value(_ readout: SlopeReadout) -> ReadoutValue {
        guard let milliseconds = readout.milliseconds else { return ReadoutValue.pending }
        return ReadoutValue(Text(Int(milliseconds.rounded()), format: .number), unit: Text("home.unit.ms"))
    }
}

// MARK: - 天气

/// Energy today (the mock's weather entry): the sky's icon now, the forecast's time, "High energy until about 4:30 PM", how long until it
/// changes, and the strip (pencil note "Then medium energy"). Without a forecast it says which night it starts from.
private struct WeatherEntry: View {
    let readouts: HomeReadouts
    let action: () -> Void

    @Environment(\.calendar) private var calendar

    var body: some View {
        switch readouts.weather {
        case .forecast(let readout):
            ReadoutEntry(
                mark: ReadoutText.weatherMark(readout.current), label: Text(HomeLayout.Entry.weather.labelKey),
                stamp: ReadoutText.time(readout.forecastAt),
                title: ReadoutText.weatherTitle(readout.asSaid(at: readouts.now, calendar: calendar).title),
                identifier: HomeLayout.Entry.weather.identifier, pieceSeed: HomeLayout.Entry.weather.pieceSeed, action: action
            ) {
                ReadoutMeasure(
                    value: Self.value(readout.remaining),
                    note: readout.next.first.map { span in Text(ReadoutText.weatherThen(span.weather)) }
                ) {
                    StripMicroMark(segments: StripSegment.make(readout, now: readouts.now))
                }
            }
        case .waiting:
            ReadoutEntry(
                mark: .pending, label: Text(HomeLayout.Entry.weather.labelKey), stamp: waitStamp, title: Text(waitTitle), isPending: true,
                identifier: HomeLayout.Entry.weather.identifier, pieceSeed: HomeLayout.Entry.weather.pieceSeed, action: action
            ) {
                ReadoutMeasure(value: ReadoutValue.pending) {
                    PendingMicroMark()
                }
            }
        }
    }

    /// 还没有预报时：首跑说从第一晚开始，其余说从昨晚的睡眠开始。
    private var waitTitle: LocalizedStringKey {
        readouts.firstRun ? "home.weather.wait.firstData" : "home.weather.wait.lastNight"
    }

    /// 还没有预报时的记录时刻：首跑写「Not yet」，其余写画面那张快照的时刻。
    private var waitStamp: Text? {
        if readouts.firstRun { return Text("home.stamp.notYet") }
        return readouts.stamp.map(ReadoutText.time)
    }

    /// 「4 h 10 m」（不足一小时只写分，不足一分钟写「1 m」：换天气那一刻还没到）；不再换天气时不写数（标题已说「for the rest of the day」）。
    static func value(_ remaining: TimeInterval?) -> ReadoutValue {
        guard let remaining, let parts = DurationParts.make(countdown: remaining) else { return ReadoutValue(segments: []) }
        let minutes = ReadoutValue.Segment(number: Text(parts.minutes, format: .number), unit: Text("home.unit.minutes"))
        guard parts.hours > 0 else { return ReadoutValue(segments: [minutes]) }
        let hours = ReadoutValue.Segment(number: Text(parts.hours, format: .number), unit: Text("home.unit.hours"))
        return ReadoutValue(segments: [hours, minutes])
    }
}

// MARK: - Energy (LP4 Step C)

/// Energy (LP4-D7, 10 November 2026): the band the figure's spirit draws now, in words, with where it comes from: "Noted 2:40 PM"
/// for an answer to "How do you feel?", "Estimated" for the body's prediction (the same forecast as the sky), and until about when.
/// On a strain day the line says that the picture stays at medium at most. Neither an answer nor an estimate: "Not known yet",
/// never "medium".
/// The answer's value is not shown as a number; the measure is `privacySensitive` like the age line.
private struct EnergyEntry: View {
    let state: SpiritReadout.State
    let now: Date
    let action: () -> Void

    @Environment(\.calendar) private var calendar

    var body: some View {
        switch state {
        case .reading(let readout):
            ReadoutEntry(
                mark: .checkIn, label: Text(HomeLayout.Entry.energy.labelKey), stamp: ReadoutText.energyStamp(readout.source),
                title: Text(ReadoutText.energyBand(readout.band)), identifier: HomeLayout.Entry.energy.identifier,
                pieceSeed: HomeLayout.Entry.energy.pieceSeed, action: action
            ) {
                ReadoutMeasure(value: ReadoutValue(segments: []), context: ReadoutText.energyContext(readout, at: now, calendar: calendar))
                    .privacySensitive()
            }
        case .unknown(let lastAnswerAt):
            ReadoutEntry(
                pendingMark: .checkIn, label: Text(HomeLayout.Entry.energy.labelKey), title: Text("home.energy.unknown"),
                context: ReadoutText.energyUnknownContext(lastAnswerAt: lastAnswerAt), identifier: HomeLayout.Entry.energy.identifier,
                pieceSeed: HomeLayout.Entry.energy.pieceSeed, action: action
            )
        case .waiting:
            ReadoutEntry(
                pendingMark: .checkIn, label: Text(HomeLayout.Entry.energy.labelKey), title: Text("home.entry.pending"),
                context: Text("home.energy.wait.context"), identifier: HomeLayout.Entry.energy.identifier,
                pieceSeed: HomeLayout.Entry.energy.pieceSeed, action: action
            )
        }
    }
}

// MARK: - You today (the figure's level)

/// You today (11 November 2026; the words of D-UI-25): "Like a kid today", "Your usual self today" or "Looking old today", with the morning
/// record's one-line reason under it ("Your heart was calmer than usual last night."); no number, no years. Before this morning's
/// record: "Not set yet". The page opens the reason, the three parts, the last seven days and how it is set.
private struct FigureAgeEntry: View {
    let state: FigureAgeReadout.State
    let action: () -> Void

    var body: some View {
        switch state {
        case .reading(let readout):
            ReadoutEntry(
                mark: .person, label: Text(HomeLayout.Entry.figureAge.labelKey), title: Text(ReadoutText.figureAgeTitle(readout.level)),
                identifier: HomeLayout.Entry.figureAge.identifier, pieceSeed: HomeLayout.Entry.figureAge.pieceSeed, action: action
            ) {
                ReadoutMeasure(value: ReadoutValue(segments: []), context: Text(ReadoutText.figureAgeReason(readout)))
            }
        case .waiting:
            ReadoutEntry(
                pendingMark: .person, label: Text(HomeLayout.Entry.figureAge.labelKey), title: Text("home.figureAge.pending"),
                context: Text("home.figureAge.pending.context"), identifier: HomeLayout.Entry.figureAge.identifier,
                pieceSeed: HomeLayout.Entry.figureAge.pieceSeed, action: action
            )
        }
    }
}

// MARK: - 身体年龄

/// Body age (D-UI-25, 25 December 2026): "3 years younger than your real age" with the number beside it, open at once; "Early"
/// after the date while the engine still calibrates. Without a number the entry says what it takes (`BodyAgeFigures.Wait`).
/// Until then the number stood behind a hatched veil, with a scale and its likely range beside it, and four years either way
/// read "on par with your peers" (D-UI-10 items 3, 4 and 7).
private struct BodyAgeEntry: View {
    let state: BodyAgeFigures.State
    let action: () -> Void

    @Environment(\.calendar) private var calendar

    var body: some View {
        switch state {
        case .released(let figures):
            figuresEntry(figures, isEarly: false)
        case .early(let estimate):
            figuresEntry(estimate.figures, isEarly: true)
        case .waiting(let wait):
            ReadoutEntry(
                pendingMark: .heart, label: Text(HomeLayout.Entry.bodyAge.labelKey), title: Text("home.entry.pending"),
                context: wait == .notRead ? nil : Text(ReadoutText.bodyAgeWait(wait)), identifier: HomeLayout.Entry.bodyAge.identifier,
                pieceSeed: HomeLayout.Entry.bodyAge.pieceSeed, action: action
            )
        }
    }

    /// The number is `privacySensitive`, as every body age is (spec 10.2).
    private func figuresEntry(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        ReadoutEntry(
            mark: .heart, label: Text(HomeLayout.Entry.bodyAge.labelKey), stamp: ReadoutText.bodyAgeWeek(figures, calendar: calendar),
            title: ReadoutText.bodyAgeTitle(figures), qualifier: isEarly ? Text("home.bodyAge.earlyEstimate") : nil,
            identifier: HomeLayout.Entry.bodyAge.identifier, pieceSeed: HomeLayout.Entry.bodyAge.pieceSeed, action: action
        ) {
            ReadoutMeasure(value: ReadoutValue(ReadoutText.bodyAgeNumber(figures), unit: Text("home.unit.years")))
                .privacySensitive()
        }
    }
}

// MARK: - 今天的路

/// Steps (the mock's road entry; D-UI-10 item 8): today's steps, about how many there will be by bedtime, and the road with its ticks.
private struct RoadEntry: View {
    let state: RoadReadout.State
    let stamp: Date?
    let action: () -> Void

    var body: some View {
        switch state {
        case .reading(let readout):
            ReadoutEntry(
                mark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: stamp.map(ReadoutText.time),
                title: ReadoutText.steps(readout.steps), identifier: HomeLayout.Entry.road.identifier,
                pieceSeed: HomeLayout.Entry.road.pieceSeed, action: action
            ) {
                ReadoutMeasure(value: ReadoutValue(segments: []), context: ReadoutText.byBedtime(readout)) {
                    RoadMicroMark(position: readout.position)
                }
            }
        case .waiting:
            ReadoutEntry(
                pendingMark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: Text("home.stamp.notYet"),
                title: Text("home.road.wait"), context: Text("home.road.wait.context"), identifier: HomeLayout.Entry.road.identifier,
                pieceSeed: HomeLayout.Entry.road.pieceSeed,
                action: action
            )
        }
    }
}
