#if DEBUG
import AppPresentation
import Foundation
import VitalsCore

/// UI 测试首页场景的样例来源（Field Notebook，D-UI-10 第 22 条）：首页场景（`UITestScenario` 的 `home…`）下，组合根的 Insights、Scene、
/// Experiment 三个端口适配器先问它给的那一天（`AppEnvironment.uiTestReadouts`）——报告、详情页的序列、身体年龄周更、预报记分卡、画面那张快照、
/// 回填进度与今天的步数细节，截图巡览与无障碍审计看得到读数而不是「not yet」。
///
/// Since 31 October 2026 the sample values themselves are production code (`AppPresentation.ExampleDay`), shared with "See an
/// example" (`ExampleHome`), which ships in every build; only this mapping from launch scenarios to scripts stays in DEBUG.
/// Release 编译不进（整个文件在 `#if DEBUG` 里；`tools/check-release-harness.sh` 在发布构建里找 `UITestReadouts`）。
///
/// - 首页场景里开始专注不会换画面上的姿态（专注的流程测试用 `unlocked` 场景）。
/// - 进程里一直装着：删除全部数据之后也照样答（删除流程的测试用 `lockedExpired`，不用首页场景）。
enum UITestReadouts {

    /// 场景的样例；不是首页场景为 nil（不装样例来源）。`language`：快照字幕的语言（app 传 `AppLanguage.current`）。
    static func make(_ scenario: UITestScenario, at now: Date, calendar: Calendar, language: CopyLanguage) -> ExampleDay? {
        let script: ExampleDay.Script
        switch scenario {
        case .fresh, .lockedExpired, .unlocked, .unlockedWithHistory, .homeLookingAround:
            return nil
        case .homeCalibrated:
            script = .calibrated
        case .homeBodyAgeCalibrating:
            script = .bodyAgeCalibrating
        case .homeFirstRun:
            script = .firstRun
        case .homeFirstRunPainted:
            script = firstRunPainted
        case .homeAppleWatchOnly:
            script = .appleWatchOnly
        case .homeSteepRain:
            script = .steepRain
        case .homeLongValues:
            script = longValues
        case .homeOldTimer:
            script = oldTimer
        case .homeGoDownhill:
            script = goDownhill
        case .homeCareUphill:
            script = careUphill
        case .homeCareUphillSeat:
            script = careUphillSeat
        case .homeGoDownhillSeat:
            script = goDownhillSeat
        case .homeSteepRainSeat:
            script = steepRainSeat
        case .homeNoAdvice:
            script = noAdvice
        }
        return ExampleDay.make(script, at: now, calendar: calendar, language: language)
    }

    /// The calibrated day with the longest values Home's Notes show (9 November 2026: Roger's iPhone squeezed "Slept 6 h 43 min"
    /// and pushed the pencil notes past their cards): 12,345 steps at 100 % of the road, 10 h 43 min asleep (11 h in bed), and
    /// clear for 13 h 29 min, until 11:59 PM at the UI tests' 10:30 clock, then cloudy ("Then cloudy" beside the strip). Not a
    /// sample anyone sees: the screenshot tour's `home-moreLong` and `home-moreZoomed` stops and `LayoutDefectTests` use it.
    /// The calibrated day as an old-timer's day (the figure's daily age, phase 2): the last seven mornings recorded as child,
    /// grown-up, grown-up, old-timer, child, grown-up and, this morning, old-timer, after 5 h 50 min asleep: far enough from the usual
    /// 7 h 36 for the person's answer to give both (`NightHours.mostMinutesAsUsual`, 25 December 2026; 7 h 20 until then). Not a
    /// sample anyone sees: the screenshot tour's `home-oldTimer`, `detail-figureAge` and `notebook-week` stops (the ledger's four
    /// rows: these heads, and the calm day's recovery, sleep and steps, whose short night and low day fall on the first old-timer's
    /// day), `AccessibilityAuditTests.testNotebookWeek`, `HomeTests` and `HomeAnswersTests` use it.
    static var oldTimer: ExampleDay.Script {
        var script = ExampleDay.Script.calibrated
        script.figureAges = [.child, .middle, .middle, .old, .child, .middle, .old]
        script.asleepHours = 5 + 50.0 / 60
        script.inBedHours = 6 + 10.0 / 60
        return script
    }

    /// `oldTimer`'s day without its walk (25 December 2026): a settled picture with no sentence of its own, so that the person tells of
    /// the day on the scene Home (`SceneAnswer.speaker`), with a reason and two numbers behind it. Not a sample anyone sees: the
    /// screenshot tour's `home-scene-noAdvice` stop, `HomeAnswersTests` and the smoke test use it.
    static var noAdvice: ExampleDay.Script {
        var script = oldTimer
        script.action = nil
        return script
    }

    /// The first run over a painted, unsettled picture (24 November 2026): the first run's day, but this morning's main sleep is
    /// in the store, so the unsettled picture paints its sky (clear since waking) while the road stays dashed and the body held
    /// (`SceneInputsBuilder.unsettledFacts(hasSleepRecord:)`). The backfill stays the first run's (half way), so the line is
    /// "Getting your history" with its rule. Not a sample anyone sees: the screenshot tour's `home-scene-firstRunPainted` stop,
    /// at night in the light appearance, where the pen-blue links and rule would be dark on a dark sky.
    static var firstRunPainted: ExampleDay.Script {
        var script = ExampleDay.Script.firstRun
        script.sketch = [.dashedGround, .lockedBody]
        script.weather = [ExampleDay.WeatherStep(hoursFromNow: -3.5, weather: .clear)]
        return script
    }

    /// A Go morning (2 December 2026; Roger: "那个路的坡度要有下坡、平地、上坡和很陡坡", D-UI-24: Go draws a downhill, descending to
    /// the right): the calibrated day after four good nights, HRV above its usual range on the last seven (Go these four
    /// mornings), early in the day with 1,180 steps, the figure at u 0.12, near the top of the downhill, where it stands highest
    /// on the picture. Not a sample anyone sees: the screenshot tour's `home-goDownhill` and `home-scene-goDownhill` stops and
    /// `HomeTests.testSceneWordsNeverCoverTheFigure` use it.
    static var goDownhill: ExampleDay.Script {
        var script = ExampleDay.Script.calibrated
        script.tiers = [StatusTier](repeating: .steady, count: 10) + [StatusTier](repeating: .go, count: 4)
        script.hrvNights = Array(script.hrvNights.dropLast(7)) + [55, 57, 58, 60, 59, 61, 62]
        script.steps = 1_180
        script.stepsLast120 = 520
        script.position = 0.12
        script.projectedPosition = 0.9
        return script
    }

    /// A Care morning that is a grown-up's day (5 December 2026; D-UI-24: Care draws an uphill, 11°, rising to the right; the
    /// figure's daily age, phase 2: the grown-up is the middle age): the calibrated day after three Care mornings, each recorded
    /// as a grown-up's day, HRV easing to just under its usual range on the last seven nights, cloudy since waking and clear in
    /// 3 h, 5,960 steps, the grown-up at u 0.6. That is the middle of the slope: on the 402 x 874 pt simulator and in the
    /// 375 x 667 pt layout every frame of his walk keeps his shoes 50 pt or more inside the slope, off the level ground at either
    /// end. Not a sample anyone sees: the screenshot tour's `home-careUphill` and `home-scene-careUphill` stops,
    /// `HomeTests.testSceneWordsNeverCoverTheFigure` and the smoke test use it.
    static var careUphill: ExampleDay.Script {
        var script = ExampleDay.Script.calibrated
        script.tiers = [StatusTier](repeating: .steady, count: 11) + [StatusTier](repeating: .care, count: 3)
        script.hrvNights = Array(script.hrvNights.dropLast(7)) + [44, 42, 40, 39, 38, 37, 38]
        script.figureAges = [.middle, .middle, .middle]
        script.steps = 5_960
        script.stepsLast120 = 380
        script.position = 0.6
        script.projectedPosition = 0.84
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -3.5, weather: .cloudy),
            ExampleDay.WeatherStep(hoursFromNow: 3, weather: .clear),
        ]
        return script
    }

    /// `careUphill`'s Care morning with the grown-up seated where he walked (5 December 2026; for the next Mac round: the
    /// figure seated on a slope): reading, the seat `PostureMapper` gives after ten minutes' sitting on a Care morning, at the
    /// same u 0.6, so the two pictures compare. The scene Home draws his seat (`middle.seat`; no move of his seat is drawn yet),
    /// every frame of it 41 pt or more inside the slope on the 402 x 874 pt simulator and in the 375 x 667 pt layout (u 0.34 to
    /// 0.86 would keep it there). Not a sample anyone sees: the screenshot tour's `home-scene-careUphillSeat` stop and the smoke
    /// test use it.
    static var careUphillSeat: ExampleDay.Script {
        var script = careUphill
        script.posture = .reading
        return script
    }

    /// `goDownhill`'s Go morning later on, the child seated on the downhill (5 December 2026): reading, the seat `PostureMapper`
    /// gives after ten minutes' sitting on a Go morning, at u 0.68 after 6,800 steps. Under the clear sky he is not tired, so the
    /// scene Home draws his seat (`child.seat`), every frame of it 37 pt or more inside the slope on the 402 x 874 pt simulator
    /// and in the 375 x 667 pt layout (u 0.44 to 0.88 would keep it there). Not a sample anyone sees: the screenshot tour's
    /// `home-scene-goDownhillSeat` stop and the smoke test use it.
    static var goDownhillSeat: ExampleDay.Script {
        var script = goDownhill
        script.posture = .reading
        script.steps = 6_800
        script.stepsLast120 = 380
        script.position = 0.68
        script.projectedPosition = 0.92
        return script
    }

    /// `steepRain`'s Recover morning with the child seated on the very steep slope (5 December 2026): resting, the seat
    /// `PostureMapper` gives on a Recover morning, at u 0.64 after 6,400 steps. In the rain his energy is low, so the scene Home
    /// draws his tired seat (`child.seatedTired`: he rests on `child.seat` and now and then yawns, `child.seatYawn`), every frame
    /// of both 18 pt or more inside the slope on the 402 x 874 pt simulator and in the 375 x 667 pt layout, where the 18° road is
    /// shortened (u 0.53 to 0.74 would keep it there). Not a sample anyone sees: the screenshot tour's
    /// `home-scene-steepRainSeat` stop and the smoke test use it.
    static var steepRainSeat: ExampleDay.Script {
        var script = ExampleDay.Script.steepRain
        script.posture = .resting
        script.steps = 6_400
        script.position = 0.64
        script.projectedPosition = 0.76
        return script
    }

    static var longValues: ExampleDay.Script {
        var script = ExampleDay.Script.calibrated
        script.steps = 12_345
        script.stepsLast120 = 900
        script.position = 1
        script.projectedPosition = 1
        script.asleepHours = 10 + 43.0 / 60
        script.inBedHours = 11
        // Bedtime after the change, so the forecast's day still holds it.
        script.hoursToBedtime = 14
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -3.5, weather: .clear),
            ExampleDay.WeatherStep(hoursFromNow: 13 + 29.0 / 60, weather: .cloudy),
        ]
        return script
    }
}
#endif
