import Foundation
import SceneEngine

/// 样例参数：#Preview、测试、UI 测试夹具与引导的示例画（`TourPageView`）用，不是任何人的数据；免得各处自己拼 13 个字段。
/// 体型与精神头逐档取 `SceneConstants.Scene` 的表，不另造数值。
public enum SceneSamples {

    /// 体型五档：0 年轻二级 … 2 持平 … 4 偏老二级（拄杖）；越界钳到两端。
    public static func body(tier: Int) -> BodyShape {
        let table = SceneConstants.Scene.Body.self
        let index = min(max(tier, 0), table.spineCurvature.count - 1)
        return BodyShape(
            spineCurvature: table.spineCurvature[index],
            strideScale: table.strideScale[index],
            backpackWeight: table.backpackWeight[index],
            usesCane: index == table.spineCurvature.count - 1
        )
    }

    /// 精神头与坡度同出今晨状态档（规格 10.2 轴二）：since 2 December 2026 (D-UI-24) Go downhill, Steady flat, Care uphill, Recover very steep。
    public static func spirit(for slope: SlopeTier) -> Spirit {
        switch slope {
        case .go: SceneConstants.Scene.SpiritByTier.go
        case .steady: SceneConstants.Scene.SpiritByTier.steady
        case .care: SceneConstants.Scene.SpiritByTier.care
        case .recover: SceneConstants.Scene.SpiritByTier.recover
        }
    }

    public static func parameters(
        slope: SlopeTier = .steady,
        position: Double = 0.4,
        projectedPosition: Double? = 0.7,
        weather: Weather? = .clear,
        bodyTier: Int = 2,
        spirit: Spirit? = nil,
        posture: Posture = .walking,
        keyframePhase: Double = 0,
        sketch: SketchFlags = [],
        figureOpacity: Double = 1
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: slope,
            position: position,
            projectedPosition: projectedPosition,
            weather: weather,
            body: sketch.contains(.lockedBody) ? .level : body(tier: bodyTier),
            spirit: spirit ?? Self.spirit(for: slope),
            posture: posture,
            keyframePhase: keyframePhase,
            sketch: sketch,
            figureOpacity: figureOpacity,
            subtitle: "",
            ageLine: "",
            sceneVersion: SceneEngine.version
        )
    }

    /// A sky by itself: one stretch of the day at the top of the Energy page (D-UI-28), which draws the backdrop of a picture without a road
    /// (`SceneComposition.closeSky`) and nothing else of the parameters.
    public static func sky(_ weather: Weather) -> SceneParameters {
        parameters(projectedPosition: nil, weather: weather, posture: .standing)
    }

    /// 规格 10.6「线稿态」表的四种情形；标题只供预览标注。Since SceneEngine 3.10.0 (9 November 2026) the
    /// figure is sketched only on a day with none of today's data, and calibration draws it in color with the body held level.
    public static let sketchCases: [(title: String, parameters: SceneParameters)] = [
        ("recovery 未打分：坡面虚线", parameters(sketch: [.dashedGround])),
        ("睡眠记录缺失：虚线 + 天空空白 + 按睡够的起点", parameters(position: 0.23, projectedPosition: nil, weather: nil, sketch: [.dashedGround, .emptySky])),
        ("今天什么数据都没有：全线稿、小人停在起点", parameters(position: 0, projectedPosition: nil, weather: nil, sketch: [.dashedGround, .emptySky, .figureSketch])),
        ("校准中：小人照常上色、体型锁持平", parameters(sketch: [.lockedBody])),
    ]
}
