import Foundation

/// `RobustBaseline.assess` 的档案相关选项（阶段 3 Task 2，ModelEngine 2.1.0）。纯值；由 `EngineRunner` 按
/// `snapshot.profile` 用 `forProfile(_:)` 构造，测试与校准重算按需直接构造。
///
/// 三个开关互不影响：皮温下限只改皮温通道 z 的分母；黄体期分层只改窗口成员；`channels` 只决定算哪些通道。
public struct BaselineOptions: Sendable, Equatable {
    /// 皮温通道 z 的分母下限：`z = (x − median) / max(1.4826 × MAD, skinTempScaleFloor)`。
    /// 女性用户 `EngineParameters.Baseline.femaleSkinTempScaleFloor`（0.3 °C，规格 7.1），否则 0（不设下限）。
    public let skinTempScaleFloor: Double
    /// 第 t 夜带 LUTEAL 时改用同相位窗 `rows[max(0, t−49)...t−7]` 里同为 LUTEAL 的合格夜（≥10 夜才用，否则退回标准窗）。
    /// 只对「女性且有经期记录」的档案为 true。
    public let stratifyByLuteal: Bool
    /// 只计算这些通道；不在集合里的通道不进 `median` / `mad` / `z`。校准重算只要 RHR 残差，传 `[.sleepRHR]`
    /// 省掉皮温 60 日逐值去趋势（每次 `assess` 里最贵的一段）。
    public let channels: Set<AcuteChannel>

    public init(
        skinTempScaleFloor: Double = 0,
        stratifyByLuteal: Bool = false,
        channels: Set<AcuteChannel> = Set(AcuteChannel.allCases)
    ) {
        self.skinTempScaleFloor = skinTempScaleFloor
        self.stratifyByLuteal = stratifyByLuteal
        self.channels = channels
    }

    /// 2.0.0 的行为：无下限、不分层、四通道全算。男性档案的 `forProfile` 等于它。
    public static let standard = BaselineOptions()

    /// 按档案：女性给皮温下限 0.3 °C；女性且 `menstrualCycleLengthDays` 非 nil 才分层（没有周期长度就不会有 LUTEAL 标签，
    /// 分层开关开着也是空转，但按档案决定让语义一目了然）。
    public static func forProfile(_ profile: UserProfile) -> BaselineOptions {
        let isFemale = profile.sex == .female
        return BaselineOptions(
            skinTempScaleFloor: isFemale ? EngineParameters.Baseline.femaleSkinTempScaleFloor : 0,
            stratifyByLuteal: isFemale && profile.menstrualCycleLengthDays != nil
        )
    }

    /// 同一档案选项、只算给定通道（校准重算用）。
    public func restricted(to channels: Set<AcuteChannel>) -> BaselineOptions {
        BaselineOptions(skinTempScaleFloor: skinTempScaleFloor, stratifyByLuteal: stratifyByLuteal, channels: channels)
    }
}
