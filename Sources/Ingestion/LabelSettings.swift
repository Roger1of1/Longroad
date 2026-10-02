import Foundation

/// 阶段 7 Task 15 三个标签打不打（裁定 R-P7-24、R-P7-25；W2 表的一行）。序列器（CLOCK_SHIFT、FEELING_UNWELL）与 `AltitudeDetector`
/// 按它打；引擎只认标签，规则见 `EngineParameters.Labels`。
public struct LabelSettings: Sendable, Hashable {
    /// 打 CLOCK_SHIFT（偏移恰为 ±1 小时起 3 夜）。
    public var clockShift: Bool
    /// 打 ALTITUDE 用的设置；nil = 不打。
    public var altitude: AltitudeSettings?
    /// 用户标签覆盖的夜打 FEELING_UNWELL。
    public var feelingUnwell: Bool

    public init(clockShift: Bool, altitude: AltitudeSettings?, feelingUnwell: Bool) {
        self.clockShift = clockShift
        self.altitude = altitude
        self.feelingUnwell = feelingUnwell
    }

    /// T15 之前：三个都不打（与 ModelEngine 2.15.0 的输入逐位相同）。
    public static let legacy = LabelSettings(clockShift: false, altitude: nil, feelingUnwell: false)
    /// 生产（2026-10-02，ModelEngine 2.17.0）：T15₀——打 CLOCK_SHIFT 与 FEELING_UNWELL、不打 ALTITUDE。依据第 31 节 W2 / W3 的 Linux 预览
    ///（非正式，`docs/replay-previews-linux.md`）：T15₀ 在调参与留出种子上预算全过；ALTITUDE 调参选中 A8、留出高原段红色不低于现行 → 不采纳。
    /// macOS 正式回放若结论不同就退回 `legacy`（同时退 ModelEngine 版本）。
    public static let production = withoutAltitude
    /// T15₀：只有 CLOCK_SHIFT 与 FEELING_UNWELL（W2 表把 ALTITUDE 的作用与另两者分开）。
    public static let withoutAltitude = LabelSettings(clockShift: true, altitude: nil, feelingUnwell: true)

    /// W2 表的一格：CLOCK_SHIFT 与 FEELING_UNWELL 都打，ALTITUDE 按 `altitude`。
    public static func full(altitude: AltitudeSettings) -> LabelSettings {
        LabelSettings(clockShift: true, altitude: altitude, feelingUnwell: true)
    }
}
