import Foundation

/// 线稿态标志（规格 10.6「线稿态」表）：数据不全或校准中，画面用形状而不是旧值说明「今天不知道」。可叠加。
public struct SketchFlags: OptionSet, Sendable, Codable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// 坡面画成虚线：recovery PENDING / UNSCORABLE / 临时结算 / TRAVEL 未评估 / 睡眠记录缺失。
    public static let dashedGround = SketchFlags(rawValue: 1 << 0)
    /// 天空空白：睡眠记录缺失（预报无从算起）或没有天气。
    public static let emptySky = SketchFlags(rawValue: 1 << 1)
    /// 小人线稿（只有描边、无填色、描完一半）：昨日手表佩戴不足 / HealthKit 读不到 / 校准中。
    public static let figureSketch = SketchFlags(rawValue: 1 << 2)
    /// Body locked level: baseline-age calibration, or the user turned body age off (phase 7 Task 7). Opt-out alone does not add
    /// `figureSketch`, but low watch wear or missing steps can add it on top, which gives the same flag set as calibration (LP5 audit G2).
    public static let lockedBody = SketchFlags(rawValue: 1 << 3)
}
