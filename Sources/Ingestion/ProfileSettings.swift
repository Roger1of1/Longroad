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
    /// 寿命表地区，ISO 3166-1 alpha-2（规格 6.6 微生命换算用）。默认 "CN"。
    public var lifeTableRegion: String
    /// 实验室 / 跑步测试的 VO2 max（mL/kg/min）；nil = 未校准，用 Apple 估计值。
    public var vo2MaxCalibration: Double?
    /// 规格 16 第 4 条：睡眠 RHR 的参照点可由用户调整；nil = 用引擎基线。
    public var sleepRHRReferenceOverride: Double?

    public init(
        isRegularlyTrained: Bool = false,
        lifeTableRegion: String = "CN",
        vo2MaxCalibration: Double? = nil,
        sleepRHRReferenceOverride: Double? = nil
    ) {
        self.isRegularlyTrained = isRegularlyTrained
        self.lifeTableRegion = lifeTableRegion
        self.vo2MaxCalibration = vo2MaxCalibration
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
