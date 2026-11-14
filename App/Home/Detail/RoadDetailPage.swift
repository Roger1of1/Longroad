import AppCore
import AppPresentation
import SceneEngine
import SwiftUI

/// 今天的路详情页（样稿 field-notebook 的 `roadSheet`；D-UI-10 第 8 条）：标题「62% of today's road」、今天的步数、昨晚睡了多久
/// （在床的钟点）、按此刻步速到习惯入睡大约多少步、今天的步数图、怎么算的（照实写：固定的步数台阶与睡不到 6 小时的起点扣减，
/// 不是「和你平常比」）、数据来源。还没有时说它从昨晚的睡眠开始。不画置信（第 5 条）。
///
/// On the aged pad (D-UI-15 v3, after the slope page), three cards under the header: the headline (the title, today's steps),
/// the facts (slept and by bedtime), and the steps chart with "How it's figured", a printed rule between them. While it waits,
/// the title with what it waits for, then "How it's figured". The data source sits on the sheet. The page passes no `title` to
/// the frame: the title is on the first card.
struct RoadDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?
    let close: NotebookCloseAction

    var body: some View {
        switch readouts.road {
        case .reading(let readout):
            DetailSheetFrame(
                mark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: readouts.stamp.map(ReadoutText.time),
                close: close, identifier: AccessibilityID.Detail.sheet
            ) {
                RoadReadingBody(title: Text("home.road.title \(readout.percent)"), readout: readout, firstRun: readouts.firstRun,
                                model: model, drawn: drawn)
                    .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.road.rawValue)))
            }
        case .waiting:
            DetailSheetFrame(
                mark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: Text("home.stamp.notYet"), close: close,
                identifier: AccessibilityID.Detail.sheet
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    DetailPiece(seed: DetailPieces.headline) {
                        DetailPageTitle(Text(waitTitle))
                        DetailLead(Text("detail.road.wait.lead"))
                    }
                    DetailPiece(seed: DetailPieces.chart, startsWithSection: true) {
                        RoadHowSection(firstRun: readouts.firstRun)
                    }
                    DetailSheetSection {
                        DataSourceSection(rows: model.dataSources(for: .road), showsDataByWhoop: model.showsDataByWhoop(for: .road))
                    }
                }
                .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.road.rawValue)))
            }
        }
    }

    private var waitTitle: LocalizedStringKey { "home.road.wait" }
}

/// 有读数时的正文。
private struct RoadReadingBody: View {
    let title: Text
    let readout: RoadReadout
    let firstRun: Bool
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailPiece(seed: DetailPieces.headline) {
                DetailPageTitle(title)
                DetailFigure(value: hero, caption: Text("detail.road.caption"), confidence: nil, emphasis: .underline)
                    .settles(at: "detail.road.hero", value: readout.steps ?? 0)
            }
            .inkWritesOnce(at: "detail.road.headline", data: MotionFingerprint.of(readout.steps != nil))
            DetailPiece(seed: DetailPieces.facts) {
                DetailFacts(facts: [sleptFact, bedtimeFact], rules: [])
            }
            DetailPiece(seed: DetailPieces.chart, startsWithSection: true) {
                if let detail = model.todayDetail {
                    StepsSection(detail: detail)
                    DetailPartRule()
                }
                RoadHowSection(firstRun: firstRun)
            }
            DetailSheetSection {
                DataSourceSection(rows: model.dataSources(for: .road), showsDataByWhoop: model.showsDataByWhoop(for: .road))
            }
        }
    }

    private var hero: HeroValue? {
        readout.steps.map { steps in HeroValue(settling: steps, unit: Text("home.unit.steps")) }
    }

    /// 「Slept 7 h 20 m · 11:10 PM – 6:30 AM」；昨晚的还没进来写「—」与「Not in yet」。The hours and the minutes are each a number
    /// with its unit in the small unit style, as Home's weather value is set ("4 h 10 m"); VoiceOver reads the duration as a
    /// sentence writes it ("7 h 20 min").
    private var sleptFact: DetailFact {
        let parts: DurationParts? = model.sleptHours(drawn: drawn).flatMap(DurationParts.make(hours:))
        let window: ClosedRange<Date>? = model.sleepWindow(drawn: drawn)
        return DetailFact(
            label: Text("detail.road.fact.slept"),
            value: parts.map(ReadoutText.duration),
            unit: nil,
            note: window.map { window in Text("detail.span \(ReadoutText.time(window.lowerBound)) \(ReadoutText.time(window.upperBound))") }
                ?? (parts == nil ? Text("detail.notInYet") : nil),
            segments: parts.map(Self.durationSegments)
        )
    }

    private static func durationSegments(_ parts: DurationParts) -> [ReadoutValue.Segment] {
        [
            ReadoutValue.Segment(number: Text(parts.hours, format: .number), unit: Text("home.unit.hours")),
            ReadoutValue.Segment(number: Text(parts.minutes, format: .number), unit: Text("home.unit.minutes")),
        ]
    }

    /// 「By bedtime ~9,100 steps · At today's pace, by 11 PM」；推不出来（步速、习惯入睡缺一）写「—」。
    private var bedtimeFact: DetailFact {
        let detail = model.todayDetail
        let projected: Double? = detail?.projectedSteps
        return DetailFact(
            label: Text("detail.road.fact.byBedtime"),
            value: projected.map { steps in Text("detail.road.about \(Text(Int(steps.rounded()), format: .number))") },
            unit: projected == nil ? nil : Text("home.unit.steps"),
            note: detail?.habitualBedtime.map { bedtime in
                Text("detail.road.fact.byBedtime.sub \(bedtime, format: .dateTime.hour().minute())")
            }
        )
    }
}

/// 「Steps today」：今晨起的累计与按此刻步速的虚线（`StepsCurve`）。
private struct StepsSection: View {
    let detail: SceneTodayDetail

    var body: some View {
        let actual: [StepsCurve.Point] = StepsCurve.cumulative(buckets: detail.buckets, since: detail.since, until: detail.at)
        let projection: [StepsCurve.Point]? = StepsCurve.projection(
            stepsNow: detail.stepsNow, at: detail.at, projected: detail.projectedSteps, until: detail.habitualBedtime
        )
        DetailSection(Text("detail.road.chart.title"), note: span(end: projection?.last?.at)) {
            StepsChart(actual: actual, projection: projection, stepCap: detail.stepCap)
            ChartLegend(items: legend(hasProjection: projection != nil))
        }
    }

    private func legend(hasProjection: Bool) -> [ChartLegend.Item] {
        var items: [ChartLegend.Item] = [ChartLegend.Item(swatch: .area, label: Text("detail.legend.stepsSoFar"))]
        if hasProjection {
            items.append(ChartLegend.Item(swatch: .dashed, label: Text("detail.legend.atPace")))
        }
        return items
    }

    /// 「6:30 AM – 11:00 PM」（没有虚线时到此刻）。
    private func span(end: Date?) -> Text {
        Text("detail.span \(ReadoutText.time(detail.since)) \(ReadoutText.time(end ?? detail.at))")
    }
}

/// 「How it's figured」：首跑时只有步数（还没有睡眠可扣）；其余照实写步数台阶与短睡的起点扣减。
private struct RoadHowSection: View {
    let firstRun: Bool

    var body: some View {
        if firstRun {
            HowItsFigured(Text("detail.road.how.firstRun"))
        } else {
            HowItsFigured(Text("detail.road.how \(ReadoutConstants.shortSleepHours)"))
        }
    }
}
