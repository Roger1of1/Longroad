import Experiment
import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import Storage
import VitalsCore

/// 组合根里实验数据通路的装配（阶段 4 收口：Task 8 / 10 / 11 各自留下的「还差哪几行接线」）。可测的部分都在这里，
/// app target 只剩一行调用：`ExperimentUnitService` 作会话服务的 `planner`，`fillLateOutcomes` 交给每次重建的触发中枢。
///
/// 注入的五个闭包都是**每次调用现读**，不在装配时捕获值——服务只建一次、不随档案重建，设置页改了地区、周任务定了案，下一场会话就生效：
/// - `lifecycle`：App Group 里的实验生命周期状态（`ExperimentLifecycleState`，周任务 `ExperimentAnalysisJob` 写）给的各因子模式；
/// - `isRestDay`：会话开始时刻所在当地日是否休息日，按居住地假日表（`restDay(defaults:locale:calendar:)`）；
/// - `heartRateBaseline`：`SceneService.heartRateBaseline()`——与会话成本四量同一个 HR_base 来源（三级回退、当日缓存）；
/// - `forecastInputs`：`SceneService.currentForecastInputs()`——分段自评落精神预报标签时带上「当时场景用的」输入（Task 11）；
/// - `now`：app 的时钟。
public enum ExperimentWiring {

    /// 生产的实验单元服务。`seed` 是装机种子（`EngineSeed`，与引擎同一个）；`calendar` 是 app 的日历（休息日按它的时区判；
    /// 它的时区在会话开始时刻的偏移记进单元，周分析按记下的偏移归日、归周，之后换时区不改历史单元）；`locale` 给假日表解析的
    /// 「设备地区」一环（设置页没选地区时用）。
    public static func unitService(
        store: VitalsStore, health: HealthKitSource, scene: SceneService, defaults: SharedDefaults, seed: UInt64,
        now: @escaping @Sendable () -> Date, calendar: Calendar, locale: Locale
    ) -> ExperimentUnitService {
        ExperimentUnitService(
            store: store, health: health, seed: seed, defaults: defaults,
            lifecycle: lifecycle(defaults: defaults),
            isRestDay: restDay(defaults: defaults, locale: locale, calendar: calendar),
            heartRateBaseline: { await scene.heartRateBaseline() },
            now: now,
            timeZone: calendar.timeZone,
            forecastInputs: { await scene.currentForecastInputs() }
        )
    }

    /// The device's time zone changed (30 October 2026, composition root `adoptCalendar`): `service` takes the rest day and the zone
    /// offset of the sessions it plans from now on from `calendar`, built as `unitService` built them at launch.
    public static func adopt(calendar: Calendar, in service: ExperimentUnitService, defaults: SharedDefaults, locale: Locale) async {
        await service.adopt(timeZone: calendar.timeZone, isRestDay: restDay(defaults: defaults, locale: locale, calendar: calendar))
    }

    /// 各因子本场的处理方式（缺键 = 随机）：每次开会话读一次 App Group（周任务定了案，下一场就按赢家固定）。
    public static func lifecycle(defaults: SharedDefaults) -> @Sendable () -> [ExperimentFactor: FactorMode] {
        { ExperimentLifecycleState.load(from: defaults).modes }
    }

    /// Each kind of day's own rhythm (phase 4 Task 10), for the session service: the person's own times from Settings first (spec 10.5),
    /// else the table with the winners of a settled comparison in it (`PersonalRhythm.resolve`). Read at every call, so a time changed in
    /// Settings or a verdict of the weekly analysis holds from the next session on, and in the minutes the focus button names.
    public static func rhythmForTier(defaults: SharedDefaults) -> @Sendable (StatusTier?) -> Rhythm {
        { tier in
            PersonalRhythm.resolve(
                tier: tier, userOverrides: AppPreferences.load(from: defaults).rhythmOverrides,
                modes: ExperimentLifecycleState.load(from: defaults).modes
            )
        }
    }

    /// 会话开始时刻在 `calendar` 时区里的当地日是否休息日（规格 9.2 回归的休息日指示，阶段 4 计划 Task 9「替代星期几」）。
    ///
    /// 表与引擎建行、WEEKEND 标签**同一张、同一条解析链**：`HolidayRegion.calendar(settings:locale:)`（设置页 > 设备地区 > 只判星期），
    /// 每次调用读一次设置。判定用公历（时区取 `calendar` 的）：假日表的键是公历 `yyyy-MM-dd`、星期按公历 1 = 周日，手机设成和历、
    /// 佛历时直接拿 `calendar` 取年月日会查错表（与引擎的 `Calendar.deterministic` 同一理由）。年份不在表内时与引擎一样只判星期
    ///（引擎另落 `holiday.yearNotCovered`，这里不重复记）。总有答案，不返回 nil。
    public static func restDay(defaults: SharedDefaults, locale: Locale, calendar: Calendar) -> @Sendable (Date) -> Bool? {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let civil = gregorian
        return { date in
            let holidays = HolidayRegion.calendar(settings: ProfileSettings.load(from: defaults.defaults), locale: locale)
            return holidays.dayKind(of: date, calendar: civil).kind == .restDay
        }
    }
}
