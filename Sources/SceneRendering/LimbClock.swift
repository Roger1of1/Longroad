import Foundation
import SceneEngine

/// app 满屏的肢体动画相位（规格 10.2「肢体动画只在 app 满屏那一屏」；阶段 6 裁定 R-P6-6 的美术接缝）。
///
/// 相位 = (t × 步频倍率 × 基准频率) mod 1，t 取 `timeIntervalSinceReferenceDate`（秒）。基准频率按姿态
///（`SceneRenderingConstants.Animation`：走 1.0、跑 1.5、翻书 0.25、站与歇的呼吸 0.2 Hz），步频倍率是精神头的 `cadenceScale`
///（Go 1.10 … Recover 0.80）。纯函数：同一时刻、同一参数给同一相位。
///
/// 阶段 6 Task 9 由 AppCore 的 `KeyframeClock` 迁入、与它逐位相同（`LimbClockTests` 的黄金值）：动画时钟归渲染器——屏幕只给语义参数
///（`SceneParameters.keyframePhase` 恒 0），`context.animatesLimbs` 为真时由渲染实现自己按时刻取相位（占位渲染器用
/// `TimelineView(.animation)` + 本函数）。以后的分层合成器或骨骼动画渲染器自带时钟与状态机，可以不用它；换渲染器屏幕一行不改。
public enum LimbClock {

    public static func baseFrequency(for posture: Posture) -> Double {
        switch posture {
        case .walking: SceneRenderingConstants.Animation.walkingHz
        case .running: SceneRenderingConstants.Animation.runningHz
        case .reading: SceneRenderingConstants.Animation.readingHz
        case .standing, .resting: SceneRenderingConstants.Animation.breathingHz
        }
    }

    /// ∈ [0, 1)。倍率或时刻非有限时给 0（画站定的那一帧，不让 NaN 进几何）。
    public static func phase(at date: Date, posture: Posture, spirit: Spirit) -> Double {
        let cycles = date.timeIntervalSinceReferenceDate * spirit.cadenceScale * baseFrequency(for: posture)
        guard cycles.isFinite else { return 0 }
        let fraction = cycles - cycles.rounded(.down)
        // `x − floor(x)` 在 x 为极小负数时可能舍入到 1.0：钳回左闭右开。
        return fraction < 1 ? fraction : 0
    }
}
