import Foundation
import VitalsCore

/// XCUITest 的启动场景（阶段 6 Task 3，裁定 R-P6-17）：启动参数 `-DVUITest <场景>` 让 DEBUG 构建建 `AppEnvironment.uiTest(_:)`
///（临时库目录、易失的 defaults 域、内存凭据、脚本化购买、桩 WHOOP / HealthKit / 通知授权），碰不到 App Group 真数据与真钥匙串。
///
/// 与 `DebugLaunchScreen` 同一写法：类型在 Release 里也在，`current` 的 Release 分支恒为 nil——读参数的字面量编不进发布构建
///（`tools/check-release-harness.sh` 在 Release 产物里找 `DVUITest`，找到即失败）。
///
/// Field Notebook 起（D-UI-10 第 22 条）另有五个首页场景：已解锁、引导走完；画面那张快照、数据产品、记分卡、回填进度与今天的步数由 DEBUG
/// 专用的样例来源答（`UITestReadouts`，只在这五个场景下装上），截图与无障碍审计看得到读数而不是「not yet」。
enum UITestScenario: String {
    /// 引导未完成、`trialAvailable`、WHOOP 未连（桩授权成功即存假令牌）、健康档案桩（男、1990）。
    case fresh
    /// 引导已完成、已连、有夹具快照、试用已结束；恢复购买脚本返回一笔已验证的解锁交易。
    case lockedExpired
    /// 引导已完成、已连、已解锁。
    case unlocked
    /// 同 `unlocked`，另有一张夹具快照与一条已送出的周报（`notificationSent`）。
    case unlockedWithHistory
    /// 首页：校准完的一天——Steady 的平地、晴转多云、四条读数齐（身体年龄正式值）、记分卡。
    case homeCalibrated
    /// 首页：身体年龄校准中——身体年龄给早期的数，旁边写着 "Early"（A10）。
    case homeBodyAgeCalibrating
    /// 首页：首跑、历史还在回填——未结算的画（虚线坡、空天、线稿小人），回填细线走到一半（A11），只有今天的步数。
    case homeFirstRun
    /// The first run over a painted, unsettled picture (UI plan lane 3, a follow-up to part 2; 24 November 2026): the first run as
    /// `homeFirstRun`, but this morning's sleep is in, so the unsettled picture paints its sky (clear) while the road stays dashed
    /// (`UITestReadouts.firstRunPainted`). Its backfill is the first run's, half way at the night history, so the line is
    /// "Getting your history" with the backfill's rule: the words, the rule and both links then take the picture's ink.
    case homeFirstRunPainted
    /// 首页：只戴 Apple Watch、昨晚的数据还没同步过来——虚线坡、空天、「Waiting on sleep data」；不出现 WHOOP。
    case homeAppleWatchOnly
    /// 首页：陡坡加雨（Recover 的一天）——HRV 低于平常范围；此刻下雨，过一阵转多云，傍晚又下雨。
    case homeSteepRain
    /// Home with the longest values its Notes show (9 November 2026, Roger's iPhone): the calibrated day with 12,345 steps at
    /// 100 % of the road, 10 h 43 min asleep, clear until 11:59 PM (13 h 29 m away, at the UI tests' 10:30 clock) and then
    /// cloudy (`UITestReadouts.longValues`).
    case homeLongValues
    /// Home on an old-timer's day (the figure's daily age, phase 2, 11 November 2026): the calibrated day with a week of recorded
    /// ages ending on an old-timer's day from a short night (`UITestReadouts.oldTimer`). The old level draws the illustrator's
    /// older man with his cane (the body that ships, `old`; `DrawnFigure`), so the screenshots show the path from the record to a
    /// painted body.
    case homeOldTimer
    /// Home on a Go morning (2 December 2026, D-UI-24: Go draws a downhill): the calibrated day after four good nights, early on,
    /// the figure near the top of the downhill, where it stands highest on the picture (`UITestReadouts.goDownhill`).
    case homeGoDownhill
    /// Home on a Care morning that is a grown-up's day (5 December 2026, D-UI-24: Care draws an uphill, 11°): the calibrated day
    /// after three Care mornings, each a grown-up's day, the grown-up walking on the middle of the slope
    /// (`UITestReadouts.careUphill`). The tour's first Care day and its first grown-up on Home.
    case homeCareUphill
    /// `homeCareUphill`'s morning with the grown-up seated where he walked (5 December 2026): reading, the seat `PostureMapper`
    /// gives after ten minutes' sitting on a Care morning (`UITestReadouts.careUphillSeat`).
    case homeCareUphillSeat
    /// A Go morning later on, the child seated on the downhill (5 December 2026): reading (`UITestReadouts.goDownhillSeat`).
    case homeGoDownhillSeat
    /// `homeSteepRain`'s Recover morning with the child seated on the very steep slope (5 December 2026): resting, the seat of a
    /// Recover morning, tired in the rain (`UITestReadouts.steepRainSeat`).
    case homeSteepRainSeat
    /// Home on a day that asks for nothing (25 December 2026, D-UI-25): `homeOldTimer`'s without its walk, as somebody new has it for
    /// their first six weeks, and everybody late in the evening. The scene Home's words are the person's answer then
    /// (`UITestReadouts.noAdvice`).
    case homeNoAdvice
    /// Any launch after "Look around first" (25 December 2026, D-UI-25): the first run is behind, Health and notifications are put off and
    /// the system has been asked for neither. With `-DVHome scene` a sample day stands on Home.
    case homeLookingAround

    /// 启动参数 `-DVUITest x` 由系统放进 `UserDefaults.standard` 的参数域。
    static var current: UITestScenario? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVUITest").flatMap(UITestScenario.init(rawValue:))
        #else
        nil
        #endif
    }

    /// 首启引导已走完。
    var onboardingCompleted: Bool {
        self != .fresh
    }

    /// Health and notifications were put off on the sample day's first screen: neither has been asked for.
    var looksAround: Bool {
        self == .homeLookingAround
    }

    /// WHOOP 已连（内存里有 client ID 与未过期的假令牌）。只戴 Apple Watch 的场景不连。
    var whoopConnected: Bool {
        self != .fresh && self != .homeAppleWatchOnly && self != .homeLookingAround
    }

    /// 档案设置里选的夜间来源；nil = 没选过（按 WHOOP 连没连推断，与改前一样）。
    var chosenNightSource: NightSource? {
        self == .homeAppleWatchOnly ? .appleWatch : nil
    }
}
