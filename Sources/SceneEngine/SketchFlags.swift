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
    /// 小人线稿（只有描边、无填色、描完一半）. Since SceneEngine 3.10.0 (9 November 2026, Roger's decision): only when the picture has
    /// none of today's data (`SceneComposer.hasTodayData` is false: no main sleep this morning, no step sample today, no scored
    /// settlement), and in the all-sketch pictures drawn with no snapshot, while locked or while the entitlement is pending. Neither
    /// body-age calibration nor low watch wear yesterday sets it any more, so a sketched figure always sits at the start (u = 0).
    public static let figureSketch = SketchFlags(rawValue: 1 << 2)
    /// Body locked level: baseline-age calibration, or the user turned body age off (phase 7 Task 7). Neither adds `figureSketch`
    /// since 3.10.0; a day with no data at all adds it on top of either.
    public static let lockedBody = SketchFlags(rawValue: 1 << 3)
}
