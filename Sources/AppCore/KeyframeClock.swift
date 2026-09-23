import Foundation
import SceneEngine

/// app 满屏的关键帧相位（规格 10.2「肢体动画只在 app 满屏那一屏」、10.6「`TimelineView(.animation)` 驱动关键帧相位」）。
///
/// 相位 = (t × 步频倍率 × 基准频率) mod 1，t 取 `timeIntervalSinceReferenceDate`（秒）。基准频率按姿态
///（`AppCoreConstants.Animation`：走 1.0、跑 1.5、翻书 0.25、站与歇的呼吸 0.2 Hz），步频倍率是精神头的 `cadenceScale`
///（Go 1.10 … Recover 0.80）。纯函数：同一时刻、同一参数给同一相位；渲染只读结果（阶段 3 计划 Global Constraints「UI 只读」）。
public enum KeyframeClock {

    public static func baseFrequency(for posture: Posture) -> Double {
        switch posture {
        case .walking: AppCoreConstants.Animation.walkingHz
        case .running: AppCoreConstants.Animation.runningHz
        case .reading: AppCoreConstants.Animation.readingHz
        case .standing, .resting: AppCoreConstants.Animation.breathingHz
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
