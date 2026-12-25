import Foundation
import VitalsCore

/// 用户在设置页填的档案项——HealthKit 给不出的那几样。存 App Group 的 UserDefaults，只在主 app 读写
///（设置页与首启引导经 `AppEnvironment.updateProfileSettings`，备份导入经 `AppStateBackup`），组件不读。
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
    /// 阶段 4 Task 3 起它也是公共假日表的居住地（`HolidayRegion.resolve` 走同一条链）；改了它（假日表随之换了）`EngineService`
    /// 下一次运行全量重放一次（裁定 R4-C-1，`EngineReplayReason.holidayTableChanged`）。
    public var lifeTableRegion: String?
    /// 实验室 / 跑步测试的 VO2 max（mL/kg/min）；nil = 未校准，用 Apple 估计值。
    public var vo2MaxCalibration: Double?
    /// 规格 6.3 的校准偏置 = `vo2MaxCalibration` − 填入当时算进身体年龄的手表读数（mL/kg/min; the mean of the last 60 days, or, without one,
    /// the latest of the last 90, since AgeEngine 3.8.0），**一次算好存这里、不每周重算**：
    /// 每周按当前均值重算会把 VO2 max 永远钉在实验室值上，跟踪不到之后的变化。由设置页在用户填入校准值时调
    /// `AgeInputsBuilder.vo2MaxCalibrationOffset(calibration:samples:now:)` 算好写入；nil 且 `vo2MaxCalibration` 非 nil 时
    /// `AgeInputsBuilder` 按当前均值临时算一份（首周过渡，见其注释）。
    public var vo2MaxCalibrationOffset: Double?
    /// 规格 16 第 4 条：睡眠 RHR 的参照点可由用户调整；nil = 用引擎基线。
    public var sleepRHRReferenceOverride: Double?
    /// 规格 5.7：用户登记的 WHOOP 硬件更换时刻（阶段 4 Task 4；设置页「WHOOP Device Changes」，`HardwareChangeList`）。空 = 从没换过。
    /// 每个时刻让 `FeatureRowBuilder` 把 `cycleStart ≥ 该时刻` 的第一行标为 `FeatureRow.hardwareChanged`（引擎据此放宽水平过程噪声、
    /// 重置检测器，ModelEngine 2.5.0）。顺序与重复无所谓（同一行只标一次）。
    /// 存的是时刻而不是日历日：设置页只让选日期时，存当地当天 12:00——与夜锚点（`cycleStart − 12 h` 所在的当地日）同一约定，
    /// 当天凌晨入睡的那一夜（前一晚的夜）仍归旧设备，当天晚上入睡的那一夜是新设备的第一夜。
    /// 自动检测不做（阶段 4 计划 Task 4 裁定）：WHOOP v2 的 body measurement 端点没有设备型号，「HRV 水平突变」与真实生理变化不可区分。
    /// 改了它 `EngineService` 会全量重放（已处理过的行上标记变了，`EngineReplayReason.hardwareChangesChanged`）。
    public var whoopHardwareChanges: [Date]
    /// 夜间来源（阶段 7 车道 I，裁定 R-P7-I10）。nil = 没选过，按 WHOOP 是否连接推断（`resolvedNightSource(whoopConnected:)`）。
    /// 选了就是选了：WHOOP 断开不会自动换成 Apple Watch（换来源 = 换设备，基线要重建，得是本人的决定）。
    public var nightSource: NightSource?

    public init(
        isRegularlyTrained: Bool = false,
        lifeTableRegion: String? = nil,
        vo2MaxCalibration: Double? = nil,
        vo2MaxCalibrationOffset: Double? = nil,
        sleepRHRReferenceOverride: Double? = nil,
        whoopHardwareChanges: [Date] = [],
        nightSource: NightSource? = nil
    ) {
        self.isRegularlyTrained = isRegularlyTrained
        self.lifeTableRegion = lifeTableRegion
        self.vo2MaxCalibration = vo2MaxCalibration
        self.vo2MaxCalibrationOffset = vo2MaxCalibrationOffset
        self.sleepRHRReferenceOverride = sleepRHRReferenceOverride
        self.whoopHardwareChanges = whoopHardwareChanges
        self.nightSource = nightSource
    }

    /// 实际用的夜间来源：选过就用选的；没选过时 WHOOP 已连接 → WHOOP，否则 → Apple Watch（R-P7-I10）。
    public func resolvedNightSource(whoopConnected: Bool) -> NightSource {
        nightSource ?? (whoopConnected ? .whoop : .appleWatch)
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

extension ProfileSettings {
    /// 编码用合成的 `encode(to:)`；解码手写只为一件事：阶段 4 之前存的 JSON 没有 `whoopHardwareChanges` 键，解出空列表。
    /// 可选字段的 `decodeIfPresent` 与合成解码同一语义（缺键与 null 都是 nil）。
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            isRegularlyTrained: try container.decode(Bool.self, forKey: .isRegularlyTrained),
            lifeTableRegion: try container.decodeIfPresent(String.self, forKey: .lifeTableRegion),
            vo2MaxCalibration: try container.decodeIfPresent(Double.self, forKey: .vo2MaxCalibration),
            vo2MaxCalibrationOffset: try container.decodeIfPresent(Double.self, forKey: .vo2MaxCalibrationOffset),
            sleepRHRReferenceOverride: try container.decodeIfPresent(Double.self, forKey: .sleepRHRReferenceOverride),
            whoopHardwareChanges: try container.decodeIfPresent([Date].self, forKey: .whoopHardwareChanges) ?? [],
            nightSource: try container.decodeIfPresent(NightSource.self, forKey: .nightSource)
        )
    }
}
