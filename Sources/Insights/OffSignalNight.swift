import Foundation
import ModelEngine
import VitalsCore

/// 「有点不对劲」的一夜（计划 Task 21）：从 `DailyEngineOutput` 映射的中立输入，只读急性层的输出。
public struct OffSignalNight: Sendable, Equatable {
    /// 引擎行下标（连续规则看 t − 1、红事件期看 [t − 6, t]）。
    public let dayIndex: Int
    /// 滞后稳健基线的 z（缺基线或缺观测的通道不在字典里）。
    public let baselineZ: [AcuteChannel: Double]
    public let acuteIsYellow: Bool
    public let cusumIsRed: Bool
    /// 确认成立但次要通道门没开（规格 7.1）。
    public let cusumGateWithheld: Bool
    /// 当夜急性判定是 R4 热夜：皮温的超出不算。
    public let isHotNight: Bool
    public let labels: Set<ContextLabel>
    /// 这一夜的红此刻已被 R3 改标 TRANSIENT_IMMUNE（撤销）。
    public let redRevoked: Bool

    public init(
        dayIndex: Int, baselineZ: [AcuteChannel: Double], acuteIsYellow: Bool, cusumIsRed: Bool, cusumGateWithheld: Bool,
        isHotNight: Bool, labels: Set<ContextLabel>, redRevoked: Bool
    ) {
        self.dayIndex = dayIndex
        self.baselineZ = baselineZ
        self.acuteIsYellow = acuteIsYellow
        self.cusumIsRed = cusumIsRed
        self.cusumGateWithheld = cusumGateWithheld
        self.isHotNight = isHotNight
        self.labels = labels
        self.redRevoked = redRevoked
    }

    /// 从引擎输出映射；`revised` = 此刻被 R3 改标 TRANSIENT_IMMUNE 的行下标（引擎的事后改标，`EngineService.currentRelabels()`）。
    public init(output: DailyEngineOutput, revised: Set<Int>) {
        self.init(
            dayIndex: output.dayIndex, baselineZ: output.baselineZ, acuteIsYellow: output.acuteIsYellow, cusumIsRed: output.cusumIsRed,
            cusumGateWithheld: output.cusumGateWithheld, isHotNight: output.acute == .hotNight, labels: output.labels,
            redRevoked: revised.contains(output.dayIndex)
        )
    }
}
