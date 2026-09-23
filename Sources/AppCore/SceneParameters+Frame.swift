import Foundation
import SceneEngine

extension SceneParameters {

    /// app 屏逐帧用：只换姿态与关键帧相位，其余字段原样（相位只影响肢体几何，不改任何语义量）。
    func replacingFrame(posture: Posture, keyframePhase: Double) -> SceneParameters {
        SceneParameters(
            slopeTier: slopeTier,
            position: position,
            projectedPosition: projectedPosition,
            weather: weather,
            body: body,
            spirit: spirit,
            posture: posture,
            keyframePhase: keyframePhase,
            sketch: sketch,
            figureOpacity: figureOpacity,
            subtitle: subtitle,
            ageLine: ageLine,
            sceneVersion: sceneVersion
        )
    }
}
