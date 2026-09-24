import Foundation

/// 用户在设置页填的档案项——HealthKit 给不出的那几样。存 App Group 的 UserDefaults，
/// 主 app 写、widget 只读（阶段 3 Task 15 的设置页是唯一写入者）。
///
/// 与 `UserProfile` 的分工：`UserProfile` 是引擎的输入（性别、整年年龄、训练者、周期长度），
/// 由 `UserProfileBuilder` 从 HealthKit 读数 + 本类型合成；本类型只装用户自述与校准值。
public struct ProfileSettings: Sendable, Equatable, Codable {
    /// App Group UserDefaults 里的键。值是本类型的 JSON（`.sortedKeys`）。
    public static let defaultsKey = "profile.settings"

    /// 用户自述规律训练者（规格 5.6：ln rMSSD 先验中心 +0.25）。
    public var isRegularlyTrained: Bool
    /// 寿命表地区，ISO 3166-1 alpha-2（规格 6.6 微生命换算用）。**nil = 跟随设备「地区」设置**
    ///（`LifeTableRegion.resolve`：`Locale.region`，不是语言；阶段 3 Task 11 裁定），设置页显式选了才非 nil。
    /// 阶段 4 Task 3 起它也是公共假日表的居住地（`HolidayRegion.resolve` 走同一条链）。
    public var lifeTableRegion: String?
    /// 实验室 / 跑步测试的 VO2 max（mL/kg/min）；nil = 未校准，用 Apple 估计值。
    public var vo2MaxCalibration: Double?
    /// 规格 6.3 的校准偏置 = `vo2MaxCalibration` − 填入当时的 Apple 60 日均值（mL/kg/min），**一次算好存这里、不每周重算**：
    /// 每周按当前均值重算会把 VO2 max 永远钉在实验室值上，跟踪不到之后的变化。由设置页在用户填入校准值时调
    /// `AgeInputsBuilder.vo2MaxCalibrationOffset(calibration:samples:)` 算好写入；nil 且 `vo2MaxCalibration` 非 nil 时
    /// `AgeInputsBuilder` 按当前均值临时算一份（首周过渡，见其注释）。
    public var vo2MaxCalibrationOffset: Double?
    /// 规格 16 第 4 条：睡眠 RHR 的参照点可由用户调整；nil = 用引擎基线。
    public var sleepRHRReferenceOverride: Double?

    public init(
        isRegularlyTrained: Bool = false,
        lifeTableRegion: String? = nil,
        vo2MaxCalibration: Double? = nil,
        vo2MaxCalibrationOffset: Double? = nil,
        sleepRHRReferenceOverride: Double? = nil
    ) {
        self.isRegularlyTrained = isRegularlyTrained
        self.lifeTableRegion = lifeTableRegion
        self.vo2MaxCalibration = vo2MaxCalibration
        self.vo2MaxCalibrationOffset = vo2MaxCalibrationOffset
        self.sleepRHRReferenceOverride = sleepRHRReferenceOverride
    }

    /// 没存过、或存的内容解不开 → 默认值。解不开不是用户能修的错，退回默认比崩溃或空档案好。
    public static func load(from defaults: UserDefaults) -> ProfileSettings {
        guard let data = defaults.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(ProfileSettings.self, from: data) else {
            return ProfileSettings()
        }
        return decoded
    }

    public func save(to defaults: UserDefaults) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        // 本类型的字段都是 JSON 原生可表示的标量，编码不会失败；万一失败就不写，保留上次的值。
        guard let data = try? encoder.encode(self) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}
