import AppCore
import AppPresentation
import FocusSession
import Foundation
import SceneRendering
import SwiftUI

/// 仅 DEBUG 构建：启动参数 `-DVScreen <名字>` 直达某一屏（模拟器上没有点按手段时截图核对、UI 测试与截图巡览用；Release 恒为 nil）。
///
///     xcrun simctl launch booted com.longroad.app -DVScreen settings
///
/// `onboarding` 强制走引导；其余都跳过引导、不改「首启完成」标志（不写任何偏好）。`focus` / `sessionEnd` 经会话服务的公开入口
/// 真开（并结束）一场读书会话——走的是与点按同一条路径，不是注入假数据。
///
/// 另可直达付费墙、锁定首页（`locked`：首页按「试用已结束」画锁定卡，不改权益）、落点卡片（`landing`：场景屏把 `sampleLanding` 放进落点端口，
/// 首页照真落点画在页眉下面）、走动段的分段自评（`segmentRating`：首页按一段样例走动画会话条目，`samplePanel(at:)`）、
/// a sample exercise session on Home (`exerciseSession`)、Home with Notes open (`homeMore`)、
/// 首页读数的详情页（`detailSlope`、`detailWeather`、`detailBodyAge`、`detailRoad`：
/// 场景屏启动后直接弹出那一页）、设置的子页（`hardwareChanges`、`alertLayers`、`diagnostics`、`purchase`、`dataPage`、`deleteAll`、
/// `whoopPage`、`appleHealth`、`profile`、`walkRhythm`、`privacyPolicy`：场景屏弹出设置，设置页据 `current` 自己推到那一页）、
/// 方法页的记分卡与实验两节（`methodsScorecard`、`experiment`）与「我的感觉」
///（`checkIn`：场景屏启动后直接弹出，审计与巡览用）。另有 `-DVStep`（引导从某一步开始）、`-DVWhoopConnect oneTap`（预览将来的一键登录
/// 画法，R-P6-7）、`-DVColorScheme light|dark`（UI 测试与截图巡览的深浅）、`-DVEndSheetLarge`（见 `forcesLargeEndSheet`）、
/// `-DVQuickNoteLarge`（见 `forcesLargeQuickNote`）、
/// `-DVEndSheetSample reading|exercise`（结束弹层画样例会话，见 `endSheetSample`）、`-DVLanding acute`（落点卡片换成负荷提醒，
/// 见 `sampleLanding`）。
/// `-DVUITest` 见 `UITestScenario`。`auditLab` routes to a diagnostic screen of its own (`AuditLabScreen`, see the case).
/// The figure's actions on Home's picture (DEBUG only, 31 October 2026): `-DVFigureClip <clip>`, `-DVFigureDirector YES`,
/// `-DVFigureTriggers YES` and `-DVFigureAt <seconds>`, see `figurePreview`. The moving figure's frame pacing (DEBUG only,
/// 1 November 2026): `-DVFrameLog YES` or `-DVFrameLog <seconds>`, see `frameLog`. The moving figure drawn by Metal on a display
/// link (DEBUG only, 3 November 2026): `-DVFigureRenderer metal`, see `figureRenderer`. Home's figure drawn as another body
/// (DEBUG only, 10 November 2026): `-DVFigureBody <id>`, see `figureBody`.
enum DebugLaunchScreen: String {
    case onboarding
    case scene
    case settings
    case methods
    case focus
    /// The same session (25 December 2026) for somebody who has put notifications off, as most have at their first one: it offers "Remind me
    /// then". `UITestComposition` writes the choice, and a stub answers for the system.
    case firstFocus
    case sessionEnd
    case debug
    case paywall
    case locked
    case landing
    case segmentRating
    /// Home draws the session entry of a sample exercise session (`samplePanel(at:)`), so the UI tests can read its line; nothing
    /// is started or written.
    case exerciseSession
    case hardwareChanges
    case alertLayers
    case experiment
    case diagnostics
    case purchase
    case checkIn
    case detailSlope
    case detailWeather
    case detailBodyAge
    case detailRoad
    /// The "You today" page (the daily age's phase 2; the screenshot tour's `detail-figureAge`).
    case detailFigureAge
    /// Home with its Notes section open (D-UI-14): the readout entries unfolded under the summary line, as after a tap on "Notes"
    /// (UI tests, the accessibility audit and the screenshot tour).
    case homeMore
    /// Details for somebody without one of the widgets: the card at the foot of Today says how to add it (`WidgetOffer`; every other launch
    /// of a DEBUG build has the card closed).
    case widgetOffer
    /// Field Notebook 的设置子页（截图巡览与无障碍审计直达；场景屏弹出设置，设置页据 `current` 推到那一页）：数据页、删除确认
    ///（数据页自动打开）、WHOOP 页、Apple 健康页、「You」页、走动节奏表、隐私政策。
    case dataPage
    case deleteAll
    case whoopPage
    case appleHealth
    case profile
    case walkRhythm
    case privacyPolicy
    /// 方法页滚到预报记分卡（§ 10，下面紧跟 § 11「身体年龄怎么算」；Field Notebook 样稿 `p-meth2`，截图巡览与无障碍审计用）。
    case methodsScorecard
    /// The audit lab (`AuditLabScreen`, DEBUG only): captions in paired layout variants, so `UITests/AuditLabTests` can learn
    /// when the accessibility audit's "Text clipped" check fires for the Field Notebook layouts. Not part of the app; no tour stop.
    case auditLab
    /// "See an example" opened over Home, as after a tap on Home's link: the calm day (`example`) or the steep, rainy one
    /// (`exampleRain`, `ExampleHomeScreen` starts on it). For the screenshot tour; the example itself is in every build.
    case example
    case exampleRain
    /// The Notebook hub opened over Home, on its Today tab (`notebook`) or its Last 7 days tab (`notebookWeek`): the screenshot tour,
    /// the accessibility audit and the UI tests.
    case notebook
    case notebookWeek
    /// "How it works" opened from Settings, as after a tap on its row (`HowItWorksScreen`; D-UI-25). Its row stands only with
    /// `-DVHome scene`.
    case howItWorks
    /// "What do I need?" opened over Home, as after a tap on its link (`FirstRunNeedsPage`; D-UI-25), for the audit and the tour.
    case firstRunNeeds

    /// 启动参数 `-DVScreen x` 由系统放进 `UserDefaults.standard` 的参数域。
    static var current: DebugLaunchScreen? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVScreen").flatMap(DebugLaunchScreen.init(rawValue:))
        #else
        nil
        #endif
    }

    /// `-DVEndSheetLarge YES`：结束弹层只开整页（UI 测试的无障碍审计用：文字截断那一项在中号弹层上对整张弹层的字都报「大字号可能截断」，
    /// 审计改在整页上查截断、在中号上查其余，见 `AccessibilityAuditTests`）。Release 恒为 false。
    static var forcesLargeEndSheet: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "DVEndSheetLarge")
        #else
        false
        #endif
    }

    /// `-DVQuickNoteLarge YES`: the quick note opens as a whole page, for the accessibility audit, whose "Text clipped" check reports the words
    /// of a sheet lower than the screen whatever they do, as it did on the end sheet (`forcesLargeEndSheet`): it is asked on the page, and
    /// everything else at the note's own height (`AccessibilityAuditTests.testQuickNote`). Always false in Release.
    static var forcesLargeQuickNote: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "DVQuickNoteLarge")
        #else
        false
        #endif
    }

    /// `-DVEndSheetSample reading|exercise`（与 `-DVScreen sessionEnd` 一起用）：结束弹层的那一句、数字与时刻戳改画样例会话
    ///（`sampleEndedSession`），给截图巡览与审计——UI 测试里真开真结束的那一场不到一分钟、也没有心率桶：没有那一句，也没有「See the numbers」。
    /// 弹层照旧由真结束的那一场弹出（id、自评与收起的记忆走真路径）。Release 恒为 nil。
    static var endSheetSample: FocusKind? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "DVEndSheetSample") {
        case "reading": .reading
        case "exercise": .exercise
        default: nil
        }
        #else
        nil
        #endif
    }

    #if DEBUG
    /// 样例会话（样稿 p5）：读书今天 10:02 起 105 分钟、本人结束，坐 95 分钟、心率 +8、走动后 4 分钟回落；运动 18:12 起 48 分钟、
    /// 自动收尾、心率 +22（没有走动段）。节奏 25 / 5，心率覆盖 0.9。时刻取今天的本地时间（时刻戳与样稿同字）；id 用弹层那一场的，
    /// 弹层的 id 核对照样过。`SessionEndSheet` 的预览也用它。DEBUG only, as the other samples here (8 November 2026).
    static func sampleEndedSession(kind: FocusKind, id: UUID) -> FocusSessionState {
        let isReading: Bool = kind == .reading
        let today: Date = AppClock.now()
        let start: Date = Calendar.current.date(
            bySettingHour: isReading ? 10 : 18, minute: isReading ? 2 : 12, second: 0, of: today
        ) ?? today
        let minutes: Double = isReading ? 105 : 48
        let rhythm = Rhythm(readingMinutes: 25, walkingMinutes: 5)
        var state: FocusSessionState = FocusSessionMachine.start(kind: kind, at: start, statusTier: .steady, rhythm: rhythm, id: id)
        FocusSessionMachine.end(&state, at: start.addingTimeInterval(minutes * 60), reason: isReading ? .user : .auto)
        state.cost = FocusCost(
            elevationBPM: isReading ? 8 : 22, slopePer10Min: nil, recoveryMinutes: isReading ? 4 : nil,
            seatedMinutes: isReading ? 95 : 0, hrCoverage: 0.9
        )
        return state
    }

    /// The figure's actions on Home's picture instead of its posture (the figure-animation handoff, backlog item 4); any posture,
    /// any Home state:
    ///
    ///     -DVFigureClip sit_down            one bundled clip, again and again through its chain (a seated clip such as
    ///                                       sit_look_around sits down first and stands up after); an unknown name is ignored
    ///     -DVFigureDirector YES             the bundled state table (clips/states.json) touring its triggers, seeded
    ///     -DVFigureTriggers YES             the standing figure as Release plays it (its breathing hold and the recommended
    ///                                       trigger table's seeded idle pick every 20–40 s), whatever the posture
    ///     -DVFigureAt 3.5                   with any of them: the figure stops 3.5 s after it starts (screenshots); alone,
    ///                                       a posture's own clips (standing and resting breathe) stop 3.5 s after they start
    ///                                       and the walk walks on (the UI tests pass -DVFigureAt 0: `LaunchScenario`)
    ///
    ///     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVFigureClip wave
    ///
    /// Release builds compile none of it (this property and Home's `.environment` line are `#if DEBUG`; `SceneFigurePreview` is
    /// inert data without them); widgets and Reduce Motion keep their stills.
    static var figurePreview: SceneFigurePreview? {
        let defaults: UserDefaults = .standard
        let freezeAt: Double? = defaults.object(forKey: "DVFigureAt") == nil ? nil : defaults.double(forKey: "DVFigureAt")
        if let name = defaults.string(forKey: "DVFigureClip") {
            return SceneFigurePreview.clip(name, freezeAt: freezeAt)
        }
        if defaults.bool(forKey: "DVFigureDirector") {
            return SceneFigurePreview.director(freezeAt: freezeAt)
        }
        if defaults.bool(forKey: "DVFigureTriggers") {
            return SceneFigurePreview.triggers(freezeAt: freezeAt)
        }
        return freezeAt.map { SceneFigurePreview.postures(freezeAt: $0) }
    }
    #endif

    #if DEBUG
    /// The moving figure's frame-pacing log on Home's picture (the smooth-player research, item 1, step A): every draw of the
    /// figure's `Canvas` is recorded with `CACurrentMediaTime()` and the `TimelineView` date it was posed at, and a summary is
    /// printed to the console every 20 seconds of drawing (or every `<seconds>`): the histogram of the intervals between draws,
    /// the share within 2 ms of 33.3 ms, the hitch time, and how the dates' spacing differs from the draws' (`SceneFrameLog`).
    /// It changes nothing the figure draws or when (Roger's 30 fps cap stays):
    ///
    ///     -DVFrameLog YES                   a summary every 20 s of drawing
    ///     -DVFrameLog 10                    every 10 s
    ///
    ///     xcrun simctl launch --console booted com.longroad.app -DVUITest homeCalibrated -DVFrameLog YES
    ///
    /// With `-DVFigureClip sit_idle` too, the actions' frames are measured instead of the walk's. Release builds compile none of
    /// it (this property and Home's `.environment` line are `#if DEBUG`; `SceneFrameLog` is inert without them).
    static var frameLog: SceneFrameLog? {
        let defaults: UserDefaults = .standard
        guard let value = defaults.string(forKey: "DVFrameLog") else { return nil }
        if let seconds = Double(value), seconds > 0 { return SceneFrameLog(window: seconds) }
        return defaults.bool(forKey: "DVFrameLog") ? SceneFrameLog() : nil
    }
    #endif

    #if DEBUG
    /// Which renderer draws the moving figure on Home's picture (the GPU mesh plan's phase P2, `SceneFigureRenderer`): the fixed
    /// meshes drawn with Metal into a `CAMetalLayer` on a `CADisplayLink` at the 30 fps cap, instead of the strips in a `Canvas` on
    /// a `TimelineView`. Widgets, Reduce Motion, sketches, the reading book and every still stay on `Canvas`:
    ///
    ///     -DVFigureRenderer metal           the Metal path
    ///     -DVFigureRenderer canvas          the default
    ///
    ///     xcrun simctl launch --console booted com.longroad.app -DVUITest homeCalibrated -DVFigureRenderer metal -DVFrameLog YES
    ///
    /// With `-DVFrameLog`, the Metal path logs when each frame reached the screen (`[frame-log metal]`). Release builds compile
    /// none of it (this property and Home's `.environment` line are `#if DEBUG`; `SceneFigureRenderer` is inert without them).
    static var figureRenderer: SceneFigureRenderer {
        UserDefaults.standard.string(forKey: "DVFigureRenderer").flatMap(SceneFigureRenderer.init(rawValue:)) ?? .canvas
    }
    #endif

    #if DEBUG
    /// The body Home's figure is drawn as (DEBUG only, 10 November 2026; docs/handoffs/characters.md, "Adding a figure to the
    /// app"), for screenshots of a new age or build before the choice of body is wired: a body the app ships, or a TEST-ONLY one
    /// from the app's own bundle (`App/Debug/FigureBodies`, which only the Debug configuration bundles). An id with no whole body
    /// (its table and every image) draws the reference figure, as without the argument:
    ///
    ///     -DVFigureBody test_elder          the TEST-ONLY elder (test_child: the TEST-ONLY child)
    ///
    ///     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVFigureBody test_elder -DVFigureClip wave
    ///
    /// It goes with every other figure argument (a clip, the triggers, `-DVFigureAt`). Release builds compile none of it (this
    /// property and Home's `.environment` line are `#if DEBUG`; `SceneFigureBody` is inert data without them); widgets keep the
    /// reference figure.
    static var figureBody: SceneFigureBody? {
        UserDefaults.standard.string(forKey: "DVFigureBody").flatMap { SceneFigureBody.named($0, bundle: .main) }
    }
    #endif

    #if DEBUG
    /// `-DVLayoutWidth <points>` (DEBUG only, 9 November 2026): the app laid out this many points wide, centred on the screen, as
    /// Display Zoom lays it out. Roger's iPhone 17 Pro (402 pt) runs Display Zoom: the app is laid out 320 pt wide and scaled up
    /// to fill the screen (his screenshots of TestFlight 1567.2 measure 320), which is where Home's Notes squeezed "Slept 6 h 43
    /// min" letter by letter and pushed the pencil notes past their cards. The simulator has no Display Zoom; the screenshot
    /// tour (`home-moreZoomed`) and `LayoutDefectTests` lay Home out 320 wide with this, unscaled, so its layout is the phone's
    /// (the pixels are not scaled up). Nil without it: the screen's own width. Since 30 November 2026 the Notebook hub and the
    /// detail sheets lay themselves out in the same width (`DebugSheetLayoutWidth`; `NotebookFitTests`).
    ///
    ///     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVScreen homeMore -DVLayoutWidth 320
    static var layoutWidth: CGFloat? {
        layoutBox.width
    }

    /// `-DVLayoutWidth <width>x<height>` (DEBUG only, 20 November 2026): the app laid out in a box of that size, centred, so that a
    /// larger simulator shows the smallest phone's layout (`-DVLayoutWidth 375x667`, the iPhone SE; outside review A-1 and A-6). The
    /// box touches neither the status bar nor the home indicator, so its safe-area insets are none. Nil with a width alone.
    static var layoutHeight: CGFloat? {
        layoutBox.height
    }

    /// `-DVLayoutWidth`'s value: "320" (a width) or "375x667" (a width and a height).
    private static var layoutBox: (width: CGFloat?, height: CGFloat?) {
        guard let value = UserDefaults.standard.string(forKey: "DVLayoutWidth") else { return (nil, nil) }
        let parts: [Double] = value.split(separator: "x").compactMap { Double($0) }
        let width: CGFloat? = parts.first.flatMap { $0 > 0 ? CGFloat($0) : nil }
        let height: CGFloat? = parts.count > 1 && parts[1] > 0 ? CGFloat(parts[1]) : nil
        return (width, width == nil ? nil : height)
    }
    #endif

    /// `-DVMotion off` (DEBUG only, 10 November 2026): the notebook's motion stands still (`NotebookMotionMode.still`,
    /// docs/specs/notebook-motion.md). Ink is there complete, numbers show their value, cards and sheets are in place from their
    /// first frame, nothing blooms at launch, and every view the motion language touches is drawn by the same views as before
    /// there was motion. The UI tests and the screenshot tour pass it on every launch (`LaunchScenario.motionPin`), with the
    /// pinned clock and figure, so that screenshots and audits do not depend on when in an animation they were taken. Without
    /// it a DEBUG build moves as Release does (`tools/run-simulator.sh`). Release always moves: false there.
    ///
    ///     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVMotion off
    static var pinsMotion: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVMotion") == "off"
        #else
        false
        #endif
    }

    /// `-DVHome scene|classic` (DEBUG only, 13 November 2026): which Home is drawn (`SceneHome`). Classic by default, so every existing
    /// UI test and screenshot draws the Home it always did; `scene` draws the picture over the whole screen (`HomeScenePage`, product
    /// v3) wherever Home is not locked (its first run too, since 23 November 2026). Every other configuration draws the scene Home,
    /// Release too since 28 December 2026 (D-UI-34), so the classic Home is what no person gets any more; turning the UI suite to the
    /// scene Home and taking the classic one out is U-1 step 3, with a Mac round:
    ///
    ///     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVHome scene
    static var homeStyleIsScene: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVHome") == "scene"
        #else
        false
        #endif
    }

    /// `-DVSceneMarks YES` (DEBUG only; `-DVFigureReach YES` from 26 November to 1 December 2026, when it marked the figure's
    /// reach alone): the scene Home marks, with invisible accessibility elements, where the figure's frames reach
    /// (`SceneGeometry.figureZones`, one element per zone, `AccessibilityID.Scene.figureReach`) and what takes a touch on it: the
    /// sky's piece, the figure, the hill (`.skyPiece`, `.figure`, `.hill`; `SceneTouchLayer` hears them) and the Notebook's handle
    /// (`.handleMark`), all of them hidden from VoiceOver. The UI tests that hold the words off the figure, touch the picture and use
    /// the handle pass it (`HomeTests.testSceneWordsNeverCoverTheFigure`, `testNotebookHandleOpensTheNotebook`, `HomeTouchTests`); the
    /// marks are not for VoiceOver, so no audit or screenshot passes it.
    ///
    ///     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVHome scene -DVSceneMarks YES
    static var marksScene: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "DVSceneMarks")
        #else
        false
        #endif
    }

    /// `-DVTouchHint YES` (DEBUG only, 25 December 2026): the line that says the picture can be touched stands on the scene Home (and on
    /// a sample day) until something is, as on a new phone (`SceneHome.touchHint`). Without it DEBUG starts with the hint learned, so
    /// that every other test and screenshot draws Home as it stays.
    ///
    ///     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVHome scene -DVTouchHint YES
    static var showsTouchHint: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "DVTouchHint")
        #else
        false
        #endif
    }

    /// `-DVLink "longroad://scene?answer=recovery"` (DEBUG only, 25 December 2026): the link that starts the app, handed to the root before the
    /// composition root is built, as the system would (`AppRootView.start()`), so that a UI test can follow the widget's link without the
    /// widget.
    ///
    ///     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVHome scene -DVLink "longroad://scene?answer=recovery"
    static var link: URL? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVLink").flatMap { URL(string: $0) }
        #else
        nil
        #endif
    }

    /// `-DVRequestMark YES` (DEBUG only, 25 December 2026; the UI tests alone): how often the app has asked the system for Health access and for
    /// notifications in this run, as the value of an invisible element (`UITestRequestMark`, `AccessibilityID.Root.requests`).
    static var marksRequests: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "DVRequestMark")
        #else
        false
        #endif
    }

    /// `-DVHealthSheet dismissed` (DEBUG only, 25 December 2026; the UI tests alone): the first request for Health access in this run ends
    /// without an answer, as when Apple's sheet is swiped away; the next one is answered (`StubHealthAuthorizer`).
    static var dismissesHealthSheet: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVHealthSheet") == "dismissed"
        #else
        false
        #endif
    }

    /// `-DVScreen onboarding -DVStep profile`：引导直接从某一步开始（`OnboardingStep` 的 rawValue）。
    static var onboardingStep: OnboardingStep? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVStep").flatMap(OnboardingStep.init(rawValue:))
        #else
        nil
        #endif
    }

    /// `-DVWhoopConnect oneTap`：连接步骤按将来的画法显示（不改常量 `AppCoreConstants.Whoop.connectMethod`）。
    static var whoopConnectMethod: WhoopConnectMethod? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVWhoopConnect").flatMap(WhoopConnectMethod.init(rawValue:))
        #else
        nil
        #endif
    }

    /// `-DVColorScheme light|dark`：根视图的深浅（不带时跟随系统）。
    static var colorScheme: ColorScheme? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "DVColorScheme") {
        case "light": .light
        case "dark": .dark
        default: nil
        }
        #else
        nil
        #endif
    }

    /// 场景屏启动后直接弹出设置（设置页据 `current` 推到对应子页）。
    var opensSettings: Bool {
        switch self {
        case .settings, .hardwareChanges, .alertLayers, .diagnostics, .purchase, .dataPage, .deleteAll, .whoopPage, .appleHealth, .profile,
             .walkRhythm, .privacyPolicy, .howItWorks:
            true
        default: false
        }
    }

    /// 场景屏启动后直接弹出的详情页（截图巡览与无障碍审计用）。
    var detailPage: HomeLayout.Entry? {
        switch self {
        case .detailSlope: .slope
        case .detailWeather: .weather
        case .detailBodyAge: .bodyAge
        case .detailRoad: .road
        case .detailFigureAge: .figureAge
        default: nil
        }
    }

    #if DEBUG
    /// The sample session entry Home draws instead of a real session's: `segmentRating` and `exerciseSession`; nil for the other
    /// screens. DEBUG only, with the sample landing below (8 November 2026: they were compiled into Release, inert).
    func samplePanel(at date: Date) -> FocusPanelState? {
        switch self {
        case .segmentRating: Self.sampleWalkBreak(at: date)
        case .exerciseSession: Self.sampleExercise(at: date)
        default: nil
        }
    }

    /// `-DVScreen segmentRating` 的样例会话条目：一段 5 分钟的走动刚走了 90 秒，对着第一个读段问自评（会话号固定，不落库）。
    private static func sampleWalkBreak(at date: Date) -> FocusPanelState {
        let start: Date = date.addingTimeInterval(-90)
        let interval: ClosedRange<Date> = start...start.addingTimeInterval(300)
        return FocusPanelState(
            progress: SessionProgress(stage: .walking, interval: interval, countsDown: false),
            bucket: ProgressBucket.bucket(fraction: FocusPanelState.fraction(of: interval, at: date)),
            segmentRating: SegmentRatingPrompt(sessionID: sampleSessionID, readingIndex: 0), returnsToFocus: true
        )
    }

    /// `-DVScreen exerciseSession`: an exercise session started 10 minutes ago, running to its timeout four hours after the start
    /// (the interval `SessionProgress` gives an exercise session).
    private static func sampleExercise(at date: Date) -> FocusPanelState {
        let start: Date = date.addingTimeInterval(-600)
        let interval: ClosedRange<Date> = start...start.addingTimeInterval(FocusConstants.exerciseTimeout)
        return FocusPanelState(
            progress: SessionProgress(stage: .exercising, interval: interval, countsDown: false),
            bucket: ProgressBucket.bucket(fraction: FocusPanelState.fraction(of: interval, at: date)),
            segmentRating: nil
        )
    }

    /// 样例会话号（只在 `sampleWalkBreak` 里用）。
    private static let sampleSessionID = UUID()

    /// `-DVScreen landing` 的样例落点（截图巡览与审计对照样稿 p7 / p8 用）：缺省是周报（步行心率走高、本周的一件事），
    /// 加 `-DVLanding acute` 是 Apple 夜的负荷提醒（连续 3 晚、呼吸率、常见日常原因，a first push）。标题与正文按此刻的 app 语言经 `NotificationCopy.render`
    /// 渲染——与真落点同一个渲染，事实是示例数据；id 让卡片推得出日子（周报第 351 周 = 2026-10-04 星期日，Apple 夜 2026-10-08）。
    static var sampleLanding: NotificationLanding {
        let language = AppLanguage.current
        if landingSample == "acute" {
            // A cluster's first push as it is sent since decision 12: the breathing rate the gate saw (F4) and the
            // health-professional line (F13).
            let facts = NotificationFacts(
                layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: 3, windowWeeks: nil, cause: .commonExternal,
                action: nil, secondaryChannel: "respiratoryRate"
            )
            let id: String = AppCoreConstants.Notification.acuteIDPrefix + "aw-2026-10-08"
            let record = NotificationRecord(
                id: id, kind: .acuteInitial, cycleID: "aw-2026-10-08", dayIndex: nil, deliverAt: Date(timeIntervalSince1970: 0),
                channel: .push, facts: facts
            )
            let copy = NotificationCopy.render(record, language: language)
            return NotificationLanding(notificationID: id, kind: .acuteInitial, title: copy.title, body: copy.body)
        }
        let facts = NotificationFacts(
            layer: .longTerm, featureKey: "walkingHeartRate", worsening: true, consecutiveNights: nil, windowWeeks: 8, cause: nil,
            action: nil, actionID: "W", actionVariant: 0
        )
        let copy = NotificationCopy.render(facts, language: language)
        return NotificationLanding(
            notificationID: AppCoreConstants.Notification.weeklyIDPrefix + "351", kind: .weekly, title: copy.title, body: copy.body
        )
    }

    /// `-DVLanding acute`：样例落点换成负荷提醒（见 `sampleLanding`）。
    private static var landingSample: String? {
        UserDefaults.standard.string(forKey: "DVLanding")
    }
    #endif
}

#if DEBUG
/// The app laid out `width` points wide, centred, with grey bands either side (`DebugLaunchScreen.layoutWidth`, DEBUG only); the
/// screen's own width when `width` is nil. With `height` (`DebugLaunchScreen.layoutHeight`) also that tall, in a clipped box.
struct DebugLayoutWidth: ViewModifier {
    let width: CGFloat?
    var height: CGFloat? = nil

    @ViewBuilder
    func body(content: Content) -> some View {
        if let width, let height {
            content
                .frame(width: width, height: height)
                .clipped()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.gray.opacity(0.35))
        } else if let width {
            content
                .frame(width: width)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.gray.opacity(0.35))
        } else {
            content
        }
    }
}

/// A sheet laid out as `DebugLayoutWidth` lays out the app (`-DVLayoutWidth`, DEBUG only; 30 November 2026). A system sheet
/// covers the whole window, not the root's box, so the Notebook hub and the detail sheets lay out their content in the same width
/// themselves, centred, and their paper (`isPaper`) with grey bands either side: Display Zoom's 320-pt layout (Roger's iPhone,
/// 9 November 2026) on the 402-pt simulator, for `NotebookFitTests` and the screenshot tour's zoomed Notebook stops. The width
/// only: a sheet keeps the height the system gives it, so `375x667` lays a sheet out 375 pt wide.
struct DebugSheetLayoutWidth: ViewModifier {
    var isPaper: Bool = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if let width = DebugLaunchScreen.layoutWidth {
            content
                .frame(width: width)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isPaper ? Color.gray.opacity(0.35) : Color.clear)
        } else {
            content
        }
    }
}
#endif
