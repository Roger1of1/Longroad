import AppCore
import AppPresentation
import SceneEngine
import SwiftUI

/// The Day so far page (the road; D-UI-10 rule 8; product v3, "A metric's page"). Top to bottom: the plain name with its gloss;
/// the hero card (the share of today's road in words, the pace to bedtime, today's steps, and the steps line with its dashed
/// projection, drawn large, which a finger can read); "What it means today"; slept and by bedtime as rows; and "How it's figured"
/// and the data source, folded. The method is written as it is: fixed step stages and the start taken back after a night under
/// 6 hours, not a comparison with the person's usual. While it waits it says it starts with last night's sleep. No confidence
/// (rule 5).
struct RoadDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?
    /// Home's verdict line, the action for today, where the scene has one.
    let verdict: String?
    let close: NotebookCloseAction

    var body: some View {
        switch readouts.road {
        case .reading(let readout):
            DetailSheetFrame(
                mark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: readouts.stamp.map(ReadoutText.time),
                close: close, identifier: AccessibilityID.Detail.sheet
            ) {
                RoadReadingBody(readout: readout, firstRun: readouts.firstRun, model: model, drawn: drawn, verdict: verdict)
                    .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.road.rawValue)))
            }
        case .waiting:
            DetailSheetFrame(
                mark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: Text("home.stamp.notYet"), close: close,
                identifier: AccessibilityID.Detail.sheet
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    DetailPageHeader(title: Text(HomeLayout.Entry.road.labelKey), gloss: Text("detail.gloss.road"))
                    DetailHeroCard(state: Text(waitTitle), sub: Text("detail.road.wait.lead")) {}
                    DetailFoldedCard(sources: model.dataSources(for: .road), showsDataByWhoop: model.showsDataByWhoop(for: .road)) {
                        RoadHowText(firstRun: readouts.firstRun)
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
    let readout: RoadReadout
    let firstRun: Bool
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?
    let verdict: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailPageHeader(title: Text(HomeLayout.Entry.road.labelKey), gloss: Text("detail.gloss.road"))
            DetailHeroCard(state: Text("home.road.title \(readout.percent)"), sub: paceSub) {
                DetailFigure(value: hero, caption: Text("detail.road.caption"), confidence: nil, emphasis: .underline)
                    .settles(at: "detail.road.hero", value: readout.steps ?? 0)
                if let detail = model.todayDetail {
                    HeroDrawing {
                        StepsDrawing(detail: detail)
                    }
                }
            }
            .inkWritesOnce(at: "detail.road.headline", data: MotionFingerprint.of(readout.steps != nil))
            DetailMeansCard(sentence: Text("detail.road.means"), action: action)
            DetailPiece(seed: DetailPieces.facts) {
                DetailRows(rows: [DetailRowItem(sleptFact), DetailRowItem(bedtimeFact)])
            }
            DetailFoldedCard(sources: model.dataSources(for: .road), showsDataByWhoop: model.showsDataByWhoop(for: .road)) {
                RoadHowText(firstRun: firstRun)
            }
        }
    }

    /// "On pace for about 9,100 steps by bedtime." (nothing when the pace or the habitual bedtime is missing).
    private var paceSub: Text? {
        guard let projected = model.todayDetail?.projectedSteps else { return nil }
        return Text("detail.road.sub.pace \(Text(Int(projected.rounded()), format: .number))")
    }

    /// Home's verdict line as the action, where the scene has one.
    private var action: Text? {
        guard let verdict, !verdict.isEmpty else { return nil }
        return Text(verbatim: verdict)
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

/// 「Steps today」：今晨起的累计与按此刻步速的虚线（`StepsCurve`），and its legend. The hero card's one drawing.
private struct StepsDrawing: View {
    let detail: SceneTodayDetail

    var body: some View {
        let actual: [StepsCurve.Point] = StepsCurve.cumulative(buckets: detail.buckets, since: detail.since, until: detail.at)
        let projection: [StepsCurve.Point]? = StepsCurve.projection(
            stepsNow: detail.stepsNow, at: detail.at, projected: detail.projectedSteps, until: detail.habitualBedtime
        )
        VStack(alignment: .leading, spacing: 10) {
            Text("detail.road.chart.title")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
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
}

/// 「How it's figured」的正文：首跑时只有步数（还没有睡眠可扣）；其余照实写步数台阶与短睡的起点扣减。
private struct RoadHowText: View {
    let firstRun: Bool

    var body: some View {
        if firstRun {
            DetailParagraph(Text("detail.road.how.firstRun"))
        } else {
            DetailParagraph(Text("detail.road.how \(ReadoutConstants.shortSleepHours)"))
        }
    }
}
