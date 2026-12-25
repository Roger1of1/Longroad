import ActionEngine
import AppCore
import Foundation
import SceneEngine
import VitalsCore

/// The scene Home's three sample days (D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, 3.2, its steps from 3.12): the first
/// picture a new person sees, and Home until their own first one. All three stand at 10:30 and are the same person's
/// (`ExamplePerson`), whose usual night is 7 h 36 min and whose usual day is 7,900 steps.
///
/// Each day (`SampleDay`) is **one story**, so whatever is touched says the same thing (`ExampleSampleDayTests` holds every day to it):
///
/// | | Rested | Usual | Worn out |
/// |---|---|---|---|
/// | the hill: a week of nights | easy: heart rate variability over its usual range, four mornings now | flat: inside it | very steep: under it, seven mornings now |
/// | the sky: energy now, then | clear, medium from 2:45 PM | cloudy, high from 11:30 AM | rain, medium from 12:15 PM |
/// | the person: last night | a child: 8 h 20 min, slept longer | himself: 7 h 30 min | an old man: 5 h 50 min, slept less |
/// | steps so far, by bedtime | 3,240, about 9,100 | 2,610, about 8,300 | 1,180, about 5,000 |
/// | the day's sentence | a 25-minute walk | a 25-minute walk | an easy day |
///
/// The hill never follows from one night: the worn-out person's last seven nights are all under his usual, the last two of them short.
extension ExampleDay.Script {

    /// The person's usual night (hours) and usual day (steps), on every sample day.
    private static let usualSleep = 7.6
    private static let usualDaySteps: Double = 7_900

    /// A week of good nights: an easy hill in the sun, and a child, because last night was long too. He was an old man for a day,
    /// five mornings ago, after a short one.
    public static var rested: Self {
        var script = sampleMorning
        script.tiers = [StatusTier](repeating: .steady, count: 10) + [StatusTier](repeating: .go, count: 4)
        script.hrvNights = nights(76, around: 46) + [48, 50, 49, 52, 53, 54, 55, 57, 58, 52, 59, 60, 62, 63]
        script.sleepingHeartRates = nights(21, around: 54, scale: 0.5) + [53, 52.5, 54, 52, 51.5, 51, 50.5]
        script.asleepHours = 8 + 20.0 / 60
        script.inBedHours = 8 + 40.0 / 60
        script.sleepNights = nights(21, around: usualSleep, scale: 0.15) + [7.5, 7.8, 5.9, 7.9, 7.6, 8.4]
        script.figureAges = [.middle, .middle, .old, .middle, .middle, .child, .child]
        script.stepDays = nights(22, around: usualDaySteps, scale: 300) + [7_600, 8_900, 6_100, 8_700, 9_300, 8_420]
        script.steps = 3_240
        script.stepsLast120 = 900
        script.placeFromSteps()
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -script.hoursAwake, weather: .clear),
            ExampleDay.WeatherStep(hoursFromNow: 4.25, weather: .cloudy),
            ExampleDay.WeatherStep(hoursFromNow: 10, weather: .rain),
        ]
        script.action = ExampleDay.ActionStep(id: .walk, parameters: ActionParameters(walkMinutes: 25), variant: 1)
        return script
    }

    /// An ordinary week: a flat road under clouds that break up before noon, and the person as he usually is.
    public static var usual: Self {
        var script = sampleMorning
        script.tiers = [StatusTier](repeating: .steady, count: 14)
        script.hrvNights = nights(90, around: 46)
        script.sleepingHeartRates = nights(28, around: 54, scale: 0.5)
        script.asleepHours = 7.5
        script.inBedHours = 7 + 50.0 / 60
        script.sleepNights = nights(21, around: usualSleep, scale: 0.15) + [7.6, 8.5, 7.4, 6, 7.8, 7.6]
        script.figureAges = [.middle, .child, .middle, .old, .middle, .middle, .middle]
        script.stepDays = nights(22, around: usualDaySteps, scale: 300) + [8_300, 9_100, 7_500, 5_900, 8_200, 7_850]
        script.steps = 2_610
        script.stepsLast120 = 875
        script.placeFromSteps()
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -script.hoursAwake, weather: .cloudy),
            ExampleDay.WeatherStep(hoursFromNow: 1, weather: .clear),
            ExampleDay.WeatherStep(hoursFromNow: 10, weather: .rain),
        ]
        script.action = ExampleDay.ActionStep(id: .walk, parameters: ActionParameters(walkMinutes: 25), variant: 1)
        return script
    }

    /// A week of poor recovery: a very steep hill in the rain, and an old man, because the last two nights were short as well. He went
    /// to bed as always and woke at 5:30, so the short night has one cause and not two. On such a morning he sits
    /// (`PostureMapper`), as on a real day.
    public static var wornOut: Self {
        var script = sampleMorning
        script.tiers = [StatusTier](repeating: .steady, count: 7) + [StatusTier](repeating: .care, count: 4)
            + [StatusTier](repeating: .recover, count: 3)
        script.hrvNights = nights(77, around: 47) + [45, 43, 42, 41, 39, 38, 37, 36, 40, 35, 34, 32, 33]
        script.sleepingHeartRates = nights(21, around: 54, scale: 0.5) + [57, 58, 56, 58.5, 59, 60, 61]
        script.asleepHours = 5 + 50.0 / 60
        script.inBedHours = 6 + 10.0 / 60
        script.hoursAwake = 5
        script.sleepNights = nights(21, around: usualSleep, scale: 0.15) + [7.5, 7.3, 8.4, 7.2, 7.1, 6.1]
        script.figureAges = [.middle, .middle, .child, .middle, .middle, .old, .old]
        script.stepDays = nights(22, around: usualDaySteps, scale: 300) + [8_100, 7_700, 8_600, 7_000, 6_800, 7_300]
        script.steps = 1_180
        script.stepsLast120 = 588
        script.placeFromSteps()
        script.posture = .resting
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -script.hoursAwake, weather: .rain),
            ExampleDay.WeatherStep(hoursFromNow: 1.75, weather: .cloudy),
        ]
        script.action = ExampleDay.ActionStep(id: .easyDay, parameters: .none, variant: 0)
        return script
    }

    /// What the three days share: woken at 7:00, to bed about 11:30 PM (`hoursAwake`, `hoursToBedtime` from 10:30), a body age, and
    /// a child's day that comes from a long night.
    private static var sampleMorning: Self {
        var script = Self()
        script.bodyAge = .released
        script.childSleptLonger = true
        script.usualSleepHours = usualSleep
        script.usualSteps = usualDaySteps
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
