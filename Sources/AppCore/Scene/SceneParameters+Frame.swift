import Foundation
import SceneEngine

extension SceneParameters {

    /// app 屏取参用：只换姿态，关键帧相位置 0（阶段 6 裁定 R-P6-6：肢体动画的时钟归渲染器，屏幕给的相位恒 0），其余字段原样。
    func replacingFramePosture(_ posture: Posture) -> SceneParameters {
        SceneParameters(
            slopeTier: slopeTier,
            position: position,
            projectedPosition: projectedPosition,
            weather: weather,
            body: body,
            spirit: spirit,
            posture: posture,
            keyframePhase: 0,
            sketch: sketch,
            figureOpacity: figureOpacity,
            subtitle: subtitle,
            ageLine: ageLine,
            sceneVersion: sceneVersion,
            spiritReading: spiritReading,
            figureAge: figureAge,
            figureAgeCause: figureAgeCause,
            lastFigureAge: lastFigureAge,
            recovering: recovering,
            advice: advice,
            readout: readout
        )
    }
}
