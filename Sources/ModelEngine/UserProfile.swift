import Foundation
import VitalsCore

/// 引擎需要的最小用户画像。只影响状态布局与先验（Task 4）和月经相位（Task 5）。
/// 引擎内不做任何日历运算，`ageYears` 由调用方在构建行时算好传入。
public struct UserProfile: Sendable, Equatable, Codable {
    public let sex: Sex
    /// 年龄（年），可带小数。规格 5.6 先验表按 5 岁锚点线性插值。必须是有限非负数。
    public let ageYears: Double
    /// 用户自述规律训练者。规格 5.6：可选 +0.25 ln 上移 ln rMSSD 先验中心。
    public let isRegularlyTrained: Bool
    /// HealthKit 有月经记录时非 nil，取用户实际中位周期长度（天）；构建画像的一方在有记录但算不出中位周期时
    /// 填 `EngineParameters.FeatureModel.defaultMenstrualCycleLengthDays`（规格 5.1 默认 28）。
    /// nil 表示无记录，不加 Fourier 周期项；≤ 0 也按无记录处理。
    public let menstrualCycleLengthDays: Double?
    /// 夜间数据来自哪种设备（阶段 7 车道 I Task 33，ModelEngine 2.14.0）：决定 HRV / RHR 回归块的列（Apple 没有 strain，两列）
    /// 与慢波 HRV 噪声规则（只对 WHOOP）。缺省 `.whoop`；编码时 `.whoop` 不写键，所以 WHOOP 档案与旧快照的 JSON 逐字节不变。
    /// 它变了就是档案变了：引擎全量重放（前置条件 iv）。
    public let nightSource: NightSource
    /// 只戴 Apple Watch 时白天负荷怎么用（车道 I T33b，裁定 R-P7-I24）：L1 决定 Apple 档案回归块的列数。WHOOP 档案不看它。
    /// 缺省 `.off`；编码时 `.off` 不写键（WHOOP 档案与之前的 Apple 档案 JSON 逐字节不变）。它变了同样是档案变了：全量重放。
    public let appleLoad: AppleLoadUse

    /// 非法年龄是调用方编程错误（NaN 无法插值），与 R-3-7「维度不匹配一律 precondition」同一原则。
    public init(
        sex: Sex, ageYears: Double, isRegularlyTrained: Bool, menstrualCycleLengthDays: Double?, nightSource: NightSource = .whoop,
        appleLoad: AppleLoadUse = .off
    ) {
        precondition(ageYears.isFinite && ageYears >= 0, "ageYears 必须是有限非负数")
        self.sex = sex
        self.ageYears = ageYears
        self.isRegularlyTrained = isRegularlyTrained
        self.menstrualCycleLengthDays = menstrualCycleLengthDays
        self.nightSource = nightSource
        self.appleLoad = appleLoad
    }

    /// 同一个人换一种夜间设备（回放实验室的成对队列用）。
    public func with(nightSource: NightSource) -> UserProfile {
        UserProfile(
            sex: sex, ageYears: ageYears, isRegularlyTrained: isRegularlyTrained,
            menstrualCycleLengthDays: menstrualCycleLengthDays, nightSource: nightSource, appleLoad: appleLoad
        )
    }

    /// 同一个人换一种负荷用法（车道 I T33b 的 L∅ / L0 / L1 三行）。
    public func with(appleLoad: AppleLoadUse) -> UserProfile {
        UserProfile(
            sex: sex, ageYears: ageYears, isRegularlyTrained: isRegularlyTrained,
            menstrualCycleLengthDays: menstrualCycleLengthDays, nightSource: nightSource, appleLoad: appleLoad
        )
    }

    private enum CodingKeys: String, CodingKey {
        case sex, ageYears, isRegularlyTrained, menstrualCycleLengthDays, nightSource, appleLoad
    }

    /// 缺 `nightSource` 键（2.13.0 及以前的快照、WHOOP 档案）解出 `.whoop`；缺 `appleLoad` 键解出 `.off`。
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            sex: try container.decode(Sex.self, forKey: .sex),
            ageYears: try container.decode(Double.self, forKey: .ageYears),
            isRegularlyTrained: try container.decode(Bool.self, forKey: .isRegularlyTrained),
            menstrualCycleLengthDays: try container.decodeIfPresent(Double.self, forKey: .menstrualCycleLengthDays),
            nightSource: try container.decodeIfPresent(NightSource.self, forKey: .nightSource) ?? .whoop,
            appleLoad: try container.decodeIfPresent(AppleLoadUse.self, forKey: .appleLoad) ?? AppleLoadUse.off
        )
    }

    /// 与 2.13.0 的合成编码同一键序；`nightSource` 只在不是 `.whoop` 时写，`appleLoad` 只在不是 `.off` 时写在最后。
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sex, forKey: .sex)
        try container.encode(ageYears, forKey: .ageYears)
        try container.encode(isRegularlyTrained, forKey: .isRegularlyTrained)
        try container.encodeIfPresent(menstrualCycleLengthDays, forKey: .menstrualCycleLengthDays)
        if nightSource != .whoop {
            try container.encode(nightSource, forKey: .nightSource)
        }
        if appleLoad != .off {
            try container.encode(appleLoad, forKey: .appleLoad)
        }
    }
}
