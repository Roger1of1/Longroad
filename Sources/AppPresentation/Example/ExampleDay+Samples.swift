import ActionEngine
import AppCore
import Foundation
import SceneEngine
import VitalsCore

/// The scene Home's three sample days (D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, 3.2, its steps from 3.12 and 3.13): the
/// first picture a new person sees, and Home until their own first one. All three stand at 10:30 and are the same person's
/// (`ExamplePerson`), whose usual night is 7 h 36 min, whose usual heart rate variability is 44 to 51 ms, and whose typical day of
/// 5,800 steps is what makes a walk 25 minutes long (the goal is 8,000). Both days that ask for the walk are heading for those same
/// 5,800 without it, so with it they come to about 8,300.
///
/// Each day (`SampleDay`) is **one story**, so whatever is touched says the same thing (`ExampleSampleDayTests` holds every day to it):
///
/// | | Rested | Usual | Worn out |
/// |---|---|---|---|
/// | the hill: a week of nights | easy: 9% above his usual, over the range for four mornings now | flat: as usual | very steep: 21% below his usual, under the range for seven mornings now |
/// | the sky: energy now, then | clear, medium from 2:45 PM | cloudy, high from 11:30 AM | rain, medium from 12:15 PM |
/// | the person: last night | a child: 8 h 20 min, slept longer | himself: 7 h 30 min | an old man: 5 h 50 min, slept less |
/// | steps so far, by bedtime | 3,240, about 5,800 | 2,610, about 5,800 | 1,180, about 5,000 |
/// | the day's sentence | a 25-minute walk | a 25-minute walk | an easy day |
///
/// The hill never follows from one night: the worn-out person's last seven nights are all under his usual, the last two of them short.
extension ExampleDay.Script {

    /// The person's usual night (hours) and typical day (steps), on every sample day.
    private static let usualSleep = 7.6
    private static let typicalSteps: Double = 5_800
    /// His usual heart rate variability (ms), and the night in the middle of it: the shares above are measured from there.
    private static let usualHRV: ClosedRange<Double> = 44...51
    private static let usualHRVNight = (usualHRV.lowerBound * usualHRV.upperBound).squareRoot()

    /// A week of good nights: an easy hill in the sun, and a child, because last night was long too. He was an old man for a day,
    /// five mornings ago, after a short one.
    public static var rested: Self {
        var script = sampleMorning
        script.tiers = [StatusTier](repeating: .steady, count: 10) + [StatusTier](repeating: .go, count: 4)
        script.hrvNights = nights(76, around: usualHRVNight) + [48, 50, 50, 47, 49, 52, 52, 53, 52, 48, 52, 50, 53, 54]
        script.sleepingHeartRates = nights(21, around: 54, scale: 0.5) + [53, 52.5, 54, 52, 51.5, 51, 50.5]
        script.asleepHours = 8 + 20.0 / 60
        script.inBedHours = 8 + 40.0 / 60
        script.sleepNights = nights(21, around: usualSleep, scale: 0.15) + [7.5, 7.8, 5.9, 7.9, 7.6, 8.4]
        script.figureAges = [.middle, .middle, .old, .middle, .middle, .child, .child]
        script.stepDays = nights(22, around: typicalSteps, scale: 250) + [5_600, 6_900, 4_300, 6_500, 5_700, 5_420]
        script.steps = 3_240
        script.stepsLast120 = 394
        script.placeFromSteps()
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -script.hoursAwake, weather: .clear),
            ExampleDay.WeatherStep(hoursFromNow: 4.25, weather: .cloudy),
            ExampleDay.WeatherStep(hoursFromNow: 10, weather: .rain),
        ]
        script.action = ExampleDay.ActionStep(
            id: .walk, source: .behaviorAge, parameters: ActionParameters(walkMinutes: 25), variant: 1
        )
        return script
    }

    /// An ordinary week: a flat road under clouds that break up before noon, and the person as he usually is.
    public static var usual: Self {
        var script = sampleMorning
        script.tiers = [StatusTier](repeating: .steady, count: 14)
        script.hrvNights = nights(90, around: usualHRVNight)
        script.sleepingHeartRates = nights(28, around: 54, scale: 0.5)
        script.asleepHours = 7.5
        script.inBedHours = 7 + 50.0 / 60
        script.sleepNights = nights(21, around: usualSleep, scale: 0.15) + [7.6, 8.5, 7.4, 6, 7.8, 7.6]
        script.figureAges = [.middle, .child, .middle, .old, .middle, .middle, .middle]
        script.stepDays = nights(22, around: typicalSteps, scale: 250) + [5_750, 7_000, 5_400, 3_900, 5_700, 5_850]
        script.steps = 2_610
        script.stepsLast120 = 491
        script.placeFromSteps()
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -script.hoursAwake, weather: .cloudy),
            ExampleDay.WeatherStep(hoursFromNow: 1, weather: .clear),
            ExampleDay.WeatherStep(hoursFromNow: 10, weather: .rain),
        ]
        script.action = ExampleDay.ActionStep(
            id: .walk, source: .behaviorAge, parameters: ActionParameters(walkMinutes: 25), variant: 1
        )
        return script
    }

    /// A week of poor recovery: a very steep hill in the rain, and an old man, because the last two nights were short as well. He went
    /// to bed as always and woke at 5:30, so the short night has one cause and not two. On such a morning he sits
    /// (`PostureMapper`), as on a real day.
    public static var wornOut: Self {
        var script = sampleMorning
        script.tiers = [StatusTier](repeating: .steady, count: 7) + [StatusTier](repeating: .care, count: 4)
            + [StatusTier](repeating: .recover, count: 3)
        script.hrvNights = nights(77, around: usualHRVNight) + [49, 45, 43, 46, 43, 40, 41, 37, 42, 37, 38, 33, 35]
        script.sleepingHeartRates = nights(21, around: 54, scale: 0.5) + [57, 58, 56, 58.5, 59, 60, 61]
        script.asleepHours = 5 + 50.0 / 60
        script.inBedHours = 6 + 10.0 / 60
        script.hoursAwake = 5
        script.sleepNights = nights(21, around: usualSleep, scale: 0.15) + [7.5, 7.3, 8.4, 7.2, 7.1, 6.1]
        script.figureAges = [.middle, .middle, .child, .middle, .middle, .old, .old]
        script.stepDays = nights(22, around: typicalSteps, scale: 250) + [5_700, 6_500, 6_100, 5_000, 4_700, 5_300]
        script.steps = 1_180
        script.stepsLast120 = 588
        script.placeFromSteps()
        script.posture = .resting
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -script.hoursAwake, weather: .rain),
            ExampleDay.WeatherStep(hoursFromNow: 1.75, weather: .cloudy),
        ]
        script.action = ExampleDay.ActionStep(id: .easyDay, source: .hrvBelowBand, parameters: .none, variant: 0)
        return script
    }

    /// What the three days share: woken at 7:00, to bed about 11:30 PM (`hoursAwake`, `hoursToBedtime` from 10:30), a body age, and
    /// a child's day that comes from a long night.
    private static var sampleMorning: Self {
        var script = Self()
        script.bodyAge = .released
        script.childSleptLonger = true
        script.usualHRV = usualHRV
        script.usualSleepHours = usualSleep
        script.usualSteps = typicalSteps
        return script
    }

    /// Puts him on the road where the steps and the night put a real person (`PositionMapper` on the step ladder, whose places are
    /// the same for everybody under 60), now and by bedtime at the pace of the last two hours.
    private mutating func placeFromSteps() {
        guard let ladder = try? SceneInputsBuilder.referenceLadder(totalSleepTime: asleepHours * 3_600) else { return }
        position = PositionMapper.position(ladder: ladder, steps: steps)
        projectedPosition = hoursToBedtime.map { hours in
            PositionMapper.projection(
                ladder: ladder, steps: steps, ratePerMinute: stepsLast120 / SceneConstants.Scene.Projection.rateWindowMinutes,
                minutesRemaining: hours * 60
            )
        }
    }
}
