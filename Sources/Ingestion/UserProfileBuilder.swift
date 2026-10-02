import Foundation
import ModelEngine
import VitalsCore

/// 组合根用它把 HealthKit 的性别 / 生日、设置页的自述项与经期中位间隔合成引擎档案 `UserProfile`
/// （承接清单第一节第 5 条）。
///
/// # 为什么年龄量化到整年
///
/// `EngineService` 增量路径的前置条件 (iv) 是 `snapshot.profile == profile`。若 `ageYears` 按秒算成小数，
/// 每天的档案都与快照不等，增量路径永远走不到、天天全量重放。量化到整年（floor）后，档案只在生日当天
/// 变一次，一年最多触发一次「档案不等 → 全量重放」——可接受，且正好落在生日这一个可解释的日子。
public enum UserProfileBuilder {
    /// 经期中位间隔的可信范围（天）。规格 5.1 默认周期 28；越界值多半是漏记或误标的起点，
    /// 归 nil 比喂给 Fourier 项一个 15 天或 60 天的周期安全（承接清单第三节第 1 条）。
    /// 裁定值，规格未给：20–45 覆盖临床上「规律周期」的常见定义（21–35）再各放宽几天。
    public static let menstrualCycleLengthRange: ClosedRange<Double> = 20...45

    /// 完整岁数（floor），生日当天翻新；`date` 按 `calendar` 的时区取当地日。dob 缺年份 → nil；
    /// 生日在 `date` 之后（负年龄）→ nil。
    ///
    /// 月、日缺失时按 1 月 1 日算（HealthKit 的 `dateOfBirthComponents()` 总是三项齐全，这只是兜底）。
    /// 2 月 29 日生的人在平年于 3 月 1 日翻新——(2, 29) 与 (3, 1) 的元组比较自然给出这个结果。
    public static func ageYears(dateOfBirth: DateComponents, on date: Date, calendar: Calendar) -> Int? {
        guard let birthYear = dateOfBirth.year else { return nil }
        let birthMonth = dateOfBirth.month ?? 1
        let birthDay = dateOfBirth.day ?? 1

        let today = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = today.year, let month = today.month, let day = today.day else { return nil }

        var age = year - birthYear
        // 今年的生日还没到：按 (月, 日) 元组比较，不构造 Date、不碰时区。
        if (month, day) < (birthMonth, birthDay) {
            age -= 1
        }
        return age >= 0 ? age : nil
    }

    /// 健康 app 的轮椅使用（`HealthProfileReading.wheelchairUse`，阶段 7 Task 4）→ 身体年龄按不按轮椅用户算（T7 才消费）。
    /// 只有明确设了「是」才算；没设置、未授权或读失败（nil）按不用轮椅——步数照常是活动量，这正是没有这项读取之前的行为，
    /// 不会因为一个空着的设置把走路的人改按推动次数算。`UserProfile` 不加字段：引擎档案不变，增量路径不受影响。
    public static func usesWheelchair(_ reading: Bool?) -> Bool {
        reading == true
    }

    /// 档案周期长（阶段 7 Task 12，R-P7-17）：经期起点（`HealthKitSource.menstrualPeriodStarts` 的合并口径）相邻间隔里落在
    /// `menstrualCycleLengthRange` 的算「已登记周期」；≥ 3 个 → 它们的中位；有起点但不足 3 个 → 规格 5.1 默认 28 天
    ///（`EngineParameters.FeatureModel.defaultMenstrualCycleLengthDays`：有记录就有周期项，周期长待攒够再用个人的）；没有起点 → nil（无记录）。
    /// 之前取 HealthKit「周期开始」元数据样本、≥ 2 个起点就取间隔中位，与引擎锚点的起点口径（按记录日合并）不是同一套，这里统一到后者。
    public static func menstrualCycleLengthDays(periodStarts: [Date]) -> Double? {
        guard !periodStarts.isEmpty else { return nil }
        let model = CycleModel(periodStarts: periodStarts, fallbackCycleLengthDays: nil)
        return model.medianCycleLength ?? EngineParameters.FeatureModel.defaultMenstrualCycleLengthDays
    }

    /// sex 或 dob 缺失 → nil（组合根显示「请在健康 app 设置生日与性别」，不用默认值冒充）。
    /// `ageYears` 传 `Double(整年)`；周期长度越出 `menstrualCycleLengthRange` 归 nil。
    /// `nightSource`：组合根当前生效的夜间来源（阶段 7 车道 I，R-P7-I10 现算，不一定等于 `settings.nightSource`）；进档案（ModelEngine 2.14.0）。
    /// Apple 档案同时带生产的白天负荷用法（`EngineParameters.Covariates.appleLoadProduction`，车道 I T33b）；WHOOP 档案恒 `.off`。
    public static func profile(
        sex: Sex?, dateOfBirth: DateComponents?, settings: ProfileSettings,
        menstrualCycleLengthDays: Double?, on date: Date, calendar: Calendar, nightSource: NightSource = .whoop
    ) -> UserProfile? {
        guard let sex, let dateOfBirth,
              let wholeYears = ageYears(dateOfBirth: dateOfBirth, on: date, calendar: calendar) else {
            return nil
        }
        let cycleLength = menstrualCycleLengthDays.flatMap { length in
            menstrualCycleLengthRange.contains(length) ? length : nil
        }
        return UserProfile(
            sex: sex,
            ageYears: Double(wholeYears),
            isRegularlyTrained: settings.isRegularlyTrained,
            menstrualCycleLengthDays: cycleLength,
            nightSource: nightSource,
            appleLoad: nightSource == .appleWatch ? EngineParameters.Covariates.appleLoadProduction : AppleLoadUse.off
        )
    }
}
