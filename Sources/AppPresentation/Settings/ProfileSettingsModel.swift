import AppCore
import Foundation
import Ingestion
import Observation

/// 设置「You」页与「WHOOP Device Changes」页的模型（规格 10.6「设置页」、6.3 VO2 校准、16 第 4 条 RHR 参照点、6.6 寿命表地区、
/// 5.7 换设备；阶段 6 Task 6）。
///
/// 档案事实（性别、出生年份、经期）读自健康 app、只读（`ProfileFactsDisplay`）；其余存 `ProfileSettings`：规律训练、地区（寿命表与
/// 公共假日，R-P6-16）、VO2 max 校准、睡眠 RHR 参照点、WHOOP 换设备日（R-P6-15）。**每个写入都经 `updateProfileSettings` 恰好一次**
///（组合根存 App Group 并重建引擎一侧）；值没变不写。VO2 例外：经 `applyVO2Calibration`（组合根按填入这一刻手表算进身体年龄的读数算偏差，
/// 再自己写回）。校验沿用 `ProfileSettingsEditor`，结果给语义枚举（`VO2CalibrationMessage`、`SleepRHRReferenceMessage`），视图转成键。
@Observable @MainActor
public final class ProfileSettingsModel {

    /// VO2 max 校准输入框（mL/kg/min）；nil = 空（保存即清除校准）。
    public var vo2Input: Double?
    /// 睡眠 RHR 参照点输入框（bpm）；nil = 空（保存即恢复默认）。
    public var rhrInput: Double?
    public private(set) var vo2Message: VO2CalibrationMessage?
    public private(set) var rhrMessage: SleepRHRReferenceMessage?
    public private(set) var isSavingVO2 = false

    @ObservationIgnored private let settings: any SettingsPort
    @ObservationIgnored private let health: any HealthAccessPort
    /// 换设备日的当地日身份按公历算（`CivilCalendar.gregorian`）：`HardwareChangeDay` 只存年月日、不带纪元，手机设成和历时直接拿设备
    /// 日历取年月日会把平成的日子当成令和（2019-04-15 → 31 年，被当成晚于今天而拒绝；1996-08-01 → 8 年，存成 2026-08-01）。
    /// 与 `HomeReadoutsModel`、组合根同一理由；日期选择器与列表行照旧按设备日历格式化 `Date`。
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: @Sendable () -> Date

    public init(
        settings: any SettingsPort,
        health: any HealthAccessPort,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.settings = settings
        self.health = health
        self.calendar = CivilCalendar.gregorian(from: calendar)
        self.now = now
        vo2Input = settings.profileSettings.vo2MaxCalibration
        rhrInput = settings.profileSettings.sleepRHRReferenceOverride
    }

    // MARK: - 档案事实（只读）

    public var healthFacts: HealthProfileFacts? {
        health.healthFacts
    }

    public var facts: ProfileFactsDisplay {
        ProfileFactsDisplay(facts: health.healthFacts)
    }

    /// 还没读过健康 app 的档案就读一次（早已授权过的机器上没有别的路径会在打开这一页之前读它）。
    public func loadFactsIfNeeded() async {
        guard health.healthFacts == nil else { return }
        await health.reloadHealthFacts()
    }

    /// 「Read Again from Health」：本人在健康 app 里改了之后回来重读。
    public func reloadFacts() async {
        await health.reloadHealthFacts()
    }

    // MARK: - 规律训练、地区

    /// 规律训练者（规格 5.6）。
    public var isRegularlyTrained: Bool {
        get { settings.profileSettings.isRegularlyTrained }
        set { write { $0.isRegularlyTrained = newValue } }
    }

    /// 寿命表与公共假日的地区（ISO 3166-1 alpha-2 或 WORLD）；nil = 跟随这台 iPhone 的地区设置。
    public var region: String? {
        get { settings.profileSettings.lifeTableRegion }
        set { write { $0.lifeTableRegion = newValue } }
    }

    /// 「跟随这台 iPhone」时解析出的地区（`LifeTableRegion.resolve`，与 `HolidayRegion.resolve` 同一条链）：选择器的缺省项写明它。
    nonisolated public static func deviceDefaultRegion(locale: Locale) -> String {
        LifeTableRegion.resolve(settings: ProfileSettings(), locale: locale)
    }

    // MARK: - VO2 max 校准

    /// 已存的偏差（校准值 − 填入时手表算进身体年龄的读数）；没有为 nil。
    public var vo2Offset: Double? {
        settings.profileSettings.vo2MaxCalibrationOffset
    }

    /// 已存的校准值（不是输入框里正在改的那个）：「You」页那一行显示它（Field Notebook）；没校准为 nil。
    public var savedVO2Calibration: Double? {
        settings.profileSettings.vo2MaxCalibration
    }

    public var canSaveVO2: Bool {
        !isSavingVO2 && vo2Input != settings.profileSettings.vo2MaxCalibration
    }

    public func saveVO2() async {
        guard !isSavingVO2 else { return }
        isSavingVO2 = true
        defer { isSavingVO2 = false }
        let outcome = await settings.applyVO2Calibration(vo2Input)
        vo2Message = VO2CalibrationMessage(outcome)
        if outcome == .outOfRange {
            vo2Input = settings.profileSettings.vo2MaxCalibration
        }
    }

    // MARK: - 睡眠 RHR 参照点

    /// 已存的睡眠 RHR 参照点（本人改过的；不是输入框里正在改的那个）：「You」页那一行显示它，nil = 按性别的默认。
    public var savedSleepRHRReference: Double? {
        settings.profileSettings.sleepRHRReferenceOverride
    }

    public var canSaveRHR: Bool {
        rhrInput != settings.profileSettings.sleepRHRReferenceOverride
    }

    public func saveRHR() {
        guard let updated = ProfileSettingsEditor.applyingSleepRHRReference(rhrInput, to: settings.profileSettings) else {
            rhrMessage = .outOfRange
            rhrInput = settings.profileSettings.sleepRHRReferenceOverride
            return
        }
        if updated != settings.profileSettings {
            settings.updateProfileSettings(updated)
        }
        rhrMessage = updated.sleepRHRReferenceOverride == nil ? .resetToDefault : .saved
        rhrInput = updated.sleepRHRReferenceOverride
    }

    // MARK: - WHOOP 换设备日

    /// 登记过的换设备日，按当地日去重、降序。
    public var hardwareChangeDays: [HardwareChangeDay] {
        HardwareChangeList.days(in: settings.profileSettings, calendar: calendar)
    }

    /// 日期选择器的上限：今天（不许登记还没发生的更换）。
    public var latestSelectableDate: Date {
        now()
    }

    /// 某个换设备日在列表里显示的时刻（当地当天 12:00，格式化只取日期）。
    public func date(for day: HardwareChangeDay) -> Date {
        day.instant(calendar: calendar)
    }

    /// 能不能登记 `date` 所在的当地日：不晚于今天、也还没登记过。
    public func canAddHardwareChange(on date: Date) -> Bool {
        let day = HardwareChangeDay(instant: date, calendar: calendar)
        return HardwareChangeList.accepts(day, today: HardwareChangeDay(instant: now(), calendar: calendar))
            && !hardwareChangeDays.contains(day)
    }

    /// 登记 `date` 所在的当地日（存当地 12:00）。晚于今天 → 拒绝；同一当地日已登记 → 不写。写了返回 true。
    @discardableResult
    public func addHardwareChange(on date: Date) -> Bool {
        guard canAddHardwareChange(on: date) else { return false }
        let day = HardwareChangeDay(instant: date, calendar: calendar)
        return write { $0 = HardwareChangeDay.adding(day, to: $0, calendar: calendar) }
    }

    /// 列表的删除动作（`onDelete` 的下标对应 `hardwareChangeDays`）：一次删完、写一次。
    @discardableResult
    public func removeHardwareChanges(at offsets: IndexSet) -> Bool {
        let days = hardwareChangeDays
        let doomed = offsets.filter { days.indices.contains($0) }.map { days[$0] }
        guard !doomed.isEmpty else { return false }
        return write { profile in
            for day in doomed {
                profile = HardwareChangeDay.removing(day, from: profile, calendar: calendar)
            }
        }
    }

    // MARK: - 写回

    /// 改一份当前设置；变了才写（恰好一次 `updateProfileSettings`）。
    @discardableResult
    private func write(_ change: (inout ProfileSettings) -> Void) -> Bool {
        let current = settings.profileSettings
        var updated = current
        change(&updated)
        guard updated != current else { return false }
        settings.updateProfileSettings(updated)
        return true
    }
}
