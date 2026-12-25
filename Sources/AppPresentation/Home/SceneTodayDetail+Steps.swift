import AppCore
import Foundation

extension SceneTodayDetail {
    /// Today's steps as the line the card in Details and the Steps page draw, and the dashed line to where the day's pace leads by
    /// bedtime (`StepsCurve`): one place, so that the sentence, the card and the page give the same two numbers.
    public var stepsCurve: [StepsCurve.Point] {
        StepsCurve.cumulative(buckets: buckets, since: since, until: at)
    }

    public var stepsProjection: [StepsCurve.Point]? {
        StepsCurve.projection(stepsNow: stepsNow, at: at, projected: projectedSteps, until: habitualBedtime)
    }
}
