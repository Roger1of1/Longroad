import AppCore
import AppPresentation
import SceneEngine
import SwiftUI

/// The Steps page, behind the road's walk (`docs/plans/2026-12-25-coast-and-pages.md`, section 4; D-UI-28 and D-UI-29, 25 December 2026; D-UI-10
/// rule 8). Top to bottom: the road with him on it, close up; today's steps, where the day is heading and the goal, and the walk that today
/// asks for or what else there is to do; and one plain bar towards the goal (`StepsWay`). The day's curve, what gave the walk its length and
/// how the picture follows the steps are behind "See the numbers".
struct RoadDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let scene: SceneScreenModel
    let top: PageTop
    let close: NotebookCloseAction

    @Environment(\.calendar) private var calendar

    var body: some View {
        let goal: Int? = StepsPage.goal(ageYears: readouts.actualAge)
        PageFrame(entry: .road, daylight: top.light, close: close) {
            PagePicture(subject: .road, scene: scene, top: top)
        } content: {
            PageHead(answer: StepsPage.answer(road: readouts.road, day: day(goal: goal)))
            if let goal, case .reading(let today) = readouts.road, let bar = StepsPage.bar(today, goal: goal) {
                PageCard {
                    StepsWay(bar: bar, heading: today.byBedtime, goal: goal)
                }
            }
            NumbersFold {
                StepsNumbers(readouts: readouts, model: model)
            }
        }
    }

    private func day(goal: Int?) -> StepsPage.Day {
        let withWalk: Int? = switch readouts.advice {
        case .walk(let minutes):
            SceneDayAdvice.stepsWithWalk(minutes: Double(minutes), road: readouts.road, typicalSteps: readouts.typicalSteps)
        default: nil
        }
        return StepsPage.Day(
            goal: goal, advice: readouts.advice, withWalk: withWalk, walkIsKeptUp: readouts.walkIsKeptUp,
            call: readouts.call(calendar: calendar), isEvening: DayCall.isEvening(readouts.now, calendar: calendar)
        )
    }
}

/// Behind "See the numbers" on the Steps page: what the dashed line is and how the picture follows the steps; the day's curve, which a finger
/// can read; on a day whose advice is a walk, the steps it comes from; and the sources.
private struct StepsNumbers: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel

    var body: some View {
        FoldMethod(how)
        if case .reading = readouts.road, let detail = model.todayDetail {
            StepsDrawing(detail: detail)
        }
        if let walkReason {
            FoldText(walkReason)
                .padding(.top, 14)
        }
        FoldSources(rows: model.dataSources(for: .road), showsDataByWhoop: model.showsDataByWhoop(for: .road))
    }

    /// 首跑时只有步数（还没有睡眠可扣）；其余照实写步数台阶与短睡的起点扣减。
    private var how: Text {
        readouts.firstRun ? Text("detail.road.how.firstRun") : Text("detail.road.how \(ReadoutConstants.shortSleepHours)")
    }

    /// Why the walk is as long as it is; nothing is claimed while it is the same for everyone.
    private var walkReason: Text? {
        guard case .walk = readouts.advice,
              let walk = WalkReason.make(action: readouts.action, typicalSteps: readouts.typicalSteps, ageYears: readouts.actualAge) else {
            return nil
        }
        let typical: Text = Text(walk.steps.typical, format: .number)
        let goal: Text = Text(walk.steps.goal, format: .number)
        return walk.reachesGoal
            ? Text("detail.road.walk.closes \(walk.minutes) \(typical) \(goal)")
            : Text("detail.road.walk.closer \(walk.minutes) \(typical) \(goal)")
    }
}

/// 今晨起的累计与按此刻步速的虚线（`StepsCurve`），and its legend.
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
