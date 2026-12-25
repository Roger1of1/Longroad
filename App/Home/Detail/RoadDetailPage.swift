import AppCore
import AppPresentation
import SceneEngine
import SwiftUI

/// The Steps page (the road; D-UI-10 rule 8; product v3, "A metric's page"; the words of D-UI-25, 25 December 2026). Top to bottom: today's
/// steps and about how many there will be by bedtime; the steps' line with its dashed projection, drawn large, which a finger can
/// read; on a day whose advice is a walk, that advice and the steps it comes from; and "How it's figured" and the data source, folded.
///
/// One number for the day's steps, in the title: until 25 December 2026 the page led with a share of "today's road", printed the steps a
/// second time in the card, and the projection three times. The hours slept, which stood here because a short night takes the road's
/// start back, are on the page You today.
struct RoadDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    /// Home's sentence for the day, where the scene has one; shown here where it advises a walk.
    let verdict: String?
    let close: NotebookCloseAction

    var body: some View {
        DetailSheetFrame(
            mark: .todaysRoad, label: Text(HomeLayout.Entry.road.labelKey), stamp: stamp, close: close, identifier: AccessibilityID.Detail.sheet
        ) {
            VStack(alignment: .leading, spacing: 0) {
                switch readouts.road {
                case .reading(let readout):
                    reading(readout)
                case .waiting:
                    DetailPageHeader(state: Text("home.road.wait"))
                }
                DetailFoldedCard(sources: model.dataSources(for: .road), showsDataByWhoop: model.showsDataByWhoop(for: .road)) {
                    howText
                }
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.road.rawValue)))
        }
    }

    private var stamp: Text? {
        if case .waiting = readouts.road { return Text("home.stamp.notYet") }
        return HomeLayout.Entry.road.notebookTime
    }

    @ViewBuilder
    private func reading(_ readout: RoadReadout) -> some View {
        DetailPageHeader(state: ReadoutText.steps(readout.steps), line: ReadoutText.byBedtime(readout))
        if let detail = model.todayDetail {
            DetailHeroCard {
                StepsDrawing(detail: detail)
            }
            .inkWritesOnce(at: "detail.road.headline", data: MotionFingerprint.of(readout.byBedtime != nil))
        }
        if let walk = walkAdvice {
            DetailMeansCard(walk.sentence, reason: walk.reason)
        }
    }

    /// The day's advice where it is a walk, in Home's own words, and the steps that gave it its length (nothing is claimed while it is the
    /// same for everyone).
    private var walkAdvice: (sentence: Text, reason: Text?)? {
        guard let verdict, !verdict.isEmpty else { return nil }
        let advice = SceneDayAdvice.make(
            sentence: verdict, action: readouts.action, slope: readouts.slope, typicalSteps: readouts.typicalSteps,
            ageYears: readouts.actualAge, pages: [.road]
        )
        guard advice.page == .road else { return nil }
        // Home's own fact stands on the same steps: without it the sentence is about yesterday's walk, or no steps are behind it.
        guard advice.fact != nil,
              let walk = WalkReason.make(action: readouts.action, typicalSteps: readouts.typicalSteps, ageYears: readouts.actualAge) else {
            return (Text(verbatim: verdict), nil)
        }
        let typical: Text = Text(walk.steps.typical, format: .number)
        let goal: Text = Text(walk.steps.goal, format: .number)
        let reason: Text = walk.reachesGoal
            ? Text("detail.road.walk.closes \(walk.minutes) \(typical) \(goal)")
            : Text("detail.road.walk.closer \(walk.minutes) \(typical) \(goal)")
        return (Text(verbatim: verdict), reason)
    }

    /// 「How it's figured」的正文：首跑时只有步数（还没有睡眠可扣）；其余照实写步数台阶与短睡的起点扣减。
    private var howText: DetailParagraph {
        readouts.firstRun
            ? DetailParagraph(Text("detail.road.how.firstRun"))
            : DetailParagraph(Text("detail.road.how \(ReadoutConstants.shortSleepHours)"))
    }
}

/// 今晨起的累计与按此刻步速的虚线（`StepsCurve`），and its legend: the page's one drawing.
private struct StepsDrawing: View {
    let detail: SceneTodayDetail

    var body: some View {
        let projection: [StepsCurve.Point]? = detail.stepsProjection
        VStack(alignment: .leading, spacing: 10) {
            StepsChart(actual: detail.stepsCurve, projection: projection, stepCap: detail.stepCap)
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
